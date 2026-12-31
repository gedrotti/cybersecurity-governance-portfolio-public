Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'ADIGT.RiskScore.psm1') -Force
$script:frameworks=[ordered]@{
    ISO=@{version='ISO/IEC 27001:2022 Annex A';url='https://www.iso.org/standard/27001';ids=@('A.5.2','A.5.3','A.5.9','A.5.15','A.5.16','A.5.17','A.5.18','A.8.2','A.8.3','A.8.9')}
    NIST=@{version='NIST CSF 2.0';url='https://nvlpubs.nist.gov/nistpubs/CSWP/NIST.CSWP.29.pdf';ids=@('PR.AA-01','PR.AA-03','PR.AA-05','PR.PS-01','ID.AM-01')}
    CIS=@{version='CIS Controls v8.1';url='https://www.cisecurity.org/controls/cis-controls-navigator';ids=@('1.1','4.1','5.1','5.3','5.4','5.5','6.1','6.2','6.8')}
}
function Assert-CMKeys {
    param($Value,[string[]]$Keys)
    if($Value -isnot [System.Collections.IDictionary] -or $Value.Count -ne $Keys.Count){throw 'Unexpected mapping object structure.'}
    foreach($k in $Keys){if($Value.Keys -cnotcontains $k){throw "Missing mapping field: $k"}}
}
function Assert-CMText {
    param($Value)
    if($Value -isnot [string] -or [string]::IsNullOrWhiteSpace($Value) -or $Value.Length -gt 2000 -or $Value.Contains([char]0)){throw 'Invalid mapping text.'}
}
function Assert-CMUniqueJson {
    param([System.Text.Json.JsonElement]$Element)
    if($Element.ValueKind -eq 'Object'){
        $seen=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        foreach($p in $Element.EnumerateObject()){
            if(-not $seen.Add($p.Name)){throw 'Duplicate mapping JSON key.'}
            Assert-CMUniqueJson $p.Value
        }
    }elseif($Element.ValueKind -eq 'Array'){
        foreach($v in $Element.EnumerateArray()){Assert-CMUniqueJson $v}
    }
}
function Read-CMCatalog {
    param([string]$Path,[string[]]$ExpectedModules)
    if([string]::IsNullOrWhiteSpace($Path) -or $Path.StartsWith('\\') -or $Path.StartsWith('//')){throw 'Local mapping file required.'}
    $f=Get-Item -LiteralPath $Path -ErrorAction Stop
    if($f -isnot [IO.FileInfo] -or $f.Length -gt 262144){throw 'Invalid mapping file or size.'}
    if($f.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Mapping reparse point rejected.'}
    for($d=$f.Directory;$null -ne $d;$d=$d.Parent){if($d.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Mapping reparse point rejected.'}}
    $bytes=[IO.File]::ReadAllBytes($f.FullName)
    if($bytes.Length -gt 262144){throw 'Mapping file too large.'}
    $raw=[Text.UTF8Encoding]::new($false,$true).GetString($bytes).TrimStart([char]0xFEFF)
    $doc=[System.Text.Json.JsonDocument]::Parse($raw)
    try{Assert-CMUniqueJson $doc.RootElement}finally{$doc.Dispose()}
    $p=ConvertFrom-Json -InputObject $raw -AsHashtable -NoEnumerate -Depth 32 -DateKind String
    Assert-CMKeys $p @('schemaVersion','revision','mode','domain','basis','sources','controls','mappings')
    if(($p.schemaVersion -isnot [int] -and
        $p.schemaVersion -isnot [long]) -or
        $p.schemaVersion -ne 1 -or
        $p.mode -cne 'Fixture' -or
        $p.domain -cne 'corp.example.com' -or
        $p.basis -cne 'ModuleContextOnly' -or
        $p.revision -isnot [string] -or
        $p.revision -cnotmatch '^\d{4}-\d{2}-\d{2}\.\d+$'){
        throw 'Unsupported mapping schema or scope.'
    }
    Assert-CMKeys $p.sources @($script:frameworks.Keys)
    foreach($fw in $script:frameworks.Keys){
        Assert-CMKeys $p.sources[$fw] @('version','url')
        if($p.sources[$fw].version -cne $script:frameworks[$fw].version -or $p.sources[$fw].url -cne $script:frameworks[$fw].url){throw 'Unsupported framework version or reference.'}
    }
    if($p.controls -isnot [array] -or $p.controls.Count -lt 3 -or $p.controls.Count -gt 24 -or $p.mappings -isnot [array] -or $p.mappings.Count -ne $ExpectedModules.Count){throw 'Invalid control catalog or module rule count.'}
    $byControl=[ordered]@{};$byModule=[ordered]@{}
    foreach($c in $p.controls){
        Assert-CMKeys $c @('key','framework','id','labelEn','labelPt')
        foreach($k in $c.Keys){Assert-CMText $c[$k]}
        if($script:frameworks.Keys -cnotcontains $c.framework -or $script:frameworks[$c.framework].ids -cnotcontains $c.id -or $c.key -cne "$($c.framework):$($c.id)" -or $byControl.Contains($c.key)){throw 'Unknown or duplicate control reference.'}
        $byControl[$c.key]=$c
    }
    $used=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach($r in $p.mappings){
        Assert-CMKeys $r @('module','controls','rationaleEn','rationalePt')
        Assert-CMText $r.module;Assert-CMText $r.rationaleEn;Assert-CMText $r.rationalePt
        if($ExpectedModules -cnotcontains $r.module -or $byModule.Contains($r.module) -or $r.controls -isnot [array] -or $r.controls.Count -ne 3){throw 'Invalid or duplicate module mapping.'}
        $frameworkSeen=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
        foreach($key in $r.controls){
            Assert-CMText $key
            if($byControl.Keys -cnotcontains $key -or -not $frameworkSeen.Add($byControl[$key].framework)){throw 'Each module requires exactly one known control per framework.'}
            $null=$used.Add($key)
        }
        $byModule[$r.module]=$r
    }
    if($used.Count -ne $byControl.Count){throw 'Unused catalog control.'}
    [pscustomobject]@{catalog=$p;byControl=$byControl;byModule=$byModule;sha256=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($bytes)).ToLowerInvariant()}
}
function Get-ADComplianceAssessment {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$MappingPath,[Parameter(Mandatory)][string]$RiskPolicyPath,[string[]]$EvidencePath)
    $riskPolicy=Read-RiskPolicy $RiskPolicyPath
    $catalog=Read-CMCatalog $MappingPath @($riskPolicy.expectedModules.Keys)
    if(-not $PSBoundParameters.ContainsKey('EvidencePath')){$EvidencePath=@(Get-RiskDemoPath (Split-Path -Parent $PSScriptRoot))}
    $risk=Get-RiskAssessment -Policy $riskPolicy -EvidencePath $EvidencePath
    $links=[System.Collections.Generic.List[object]]::new()
    foreach($f in $risk.findings){
        $rule=$catalog.byModule[$f.module]
        foreach($key in $rule.controls){
            $c=$catalog.byControl[$key]
            $links.Add([pscustomobject][ordered]@{
                framework=$c.framework;
                version=$catalog.catalog.sources[$c.framework].version;
                controlId=$c.id;
                controlKey=$key;
                module=$f.module;
                findingId=$f.id;
                subject=$f.subject;
                status=$f.status;
                severity=$f.severity;
                priorityScore=$f.priorityScore;
                evidencePriority=$f.evidencePriority;
                basis='ModuleContextOnly';
                sourceSha256=$f.sourceSha256;
                rationaleEn=$rule.rationaleEn;
                rationalePt=$rule.rationalePt;
                detailEn=$f.detailEn;
                detailPt=$f.detailPt;
                recommendationEn=$f.recommendationEn;
                recommendationPt=$f.recommendationPt
            })
        }
    }
    $summaries=@(foreach($key in $catalog.byControl.Keys){
        $c=$catalog.byControl[$key]
        $modules=@($catalog.catalog.mappings|Where-Object {$_.controls -ccontains $key}|ForEach-Object module)
        $present=@($risk.modules|Where-Object {$_.availability -eq 'Present' -and $modules -ccontains $_.module})
        $presentNames=@($present|ForEach-Object module)
        $missing=@($modules|Where-Object {$_ -cnotin $presentNames})
        $pass=0;$fail=0;$unknown=0;$na=0
        foreach($m in $present){$pass+=$m.pass;$fail+=$m.fail;$unknown+=$m.unknown;$na+=$m.notApplicable}
        $app=$pass+$fail+$unknown
        $review=if($fail){'PotentialGap'}elseif($unknown){'EvidenceGap'}elseif($missing.Count){'MissingSources'}elseif($pass){'PositiveObservationsOnly'}else{'NoApplicableObservations'}
        [pscustomobject][ordered]@{
            controlKey=$key;
            framework=$c.framework;
            version=$catalog.catalog.sources[$c.framework].version;
            controlId=$c.id;
            labelEn=$c.labelEn;
            labelPt=$c.labelPt;
            basis='ModuleContextOnly';
            reviewStatus=$review;
            expectedModules=$modules;
            presentModules=$presentNames;
            missingModules=$missing;
            sourceCoverage=[math]::Round(100.0*$present.Count/$modules.Count,
                2);
            total=if($present.Count){
                $pass+$fail+$unknown+$na
            }else{
                $null
            };
            pass=if($present.Count){
                $pass
            }else{
                $null
            };
            fail=if($present.Count){
                $fail
            }else{
                $null
            };
            unknown=if($present.Count){
                $unknown
            }else{
                $null
            };
            notApplicable=if($present.Count){
                $na
            }else{
                $null
            };
            coverage=if($app){
                [math]::Round(100.0*($pass+$fail)/$app,
                    2)
            }else{
                $null
            }
        }
    })
    $frameworkSummary=@(foreach($fw in $script:frameworks.Keys){
        $cs=@($summaries|Where-Object framework -ceq $fw)
        [pscustomobject][ordered]@{
            framework=$fw;
            version=$catalog.catalog.sources[$fw].version;
            candidateControls=$cs.Count;
            potentialGap=@($cs|Where-Object reviewStatus -ceq PotentialGap).Count;
            evidenceGap=@($cs|Where-Object reviewStatus -ceq EvidenceGap).Count;
            missingSources=@($cs|Where-Object {
                $_.missingModules.Count -gt 0
            }).Count;
            positiveOnly=@($cs|Where-Object reviewStatus -ceq PositiveObservationsOnly).Count;
            noApplicable=@($cs|Where-Object reviewStatus -ceq NoApplicableObservations).Count;
            associationCount=@($links|Where-Object framework -ceq $fw).Count
        }
    })
    [pscustomobject][ordered]@{
        schemaVersion=1;
        mode='Fixture';
        domain=$risk.domain;
        basis='ModuleContextOnly';
        mappingRevision=$catalog.catalog.revision;
        mappingSha256=$catalog.sha256;
        sources=$catalog.catalog.sources;
        summary=[ordered]@{
            uniqueFindings=$risk.summary.total;
            pass=$risk.summary.pass;
            fail=$risk.summary.fail;
            unknown=$risk.summary.unknown;
            notApplicable=$risk.summary.notApplicable;
            decisionCoverage=$risk.summary.coverage;
            expectedModules=$risk.summary.expectedModules;
            presentModules=$risk.summary.presentModules;
            missingModules=$risk.summary.missingModules;
            sourceCoverage=$risk.summary.sourceCoverage;
            candidateControls=$summaries.Count;
            associations=$links.Count;
            potentialGapControls=@($summaries|Where-Object reviewStatus -ceq PotentialGap).Count;
            scope=$risk.summary.scope;
            complianceConclusion='NotAssessed'
        };
        frameworkSummary=$frameworkSummary;
        moduleEvidence=$risk.modules;
        mappingRules=$catalog.catalog.mappings;
        controls=$summaries;
        associations=@($links|Sort-Object framework,
            controlId,
            module,
            findingId -Culture en-US)
    }
}
function Protect-CMCsv {
    param($Value)
    if($null -eq $Value){return ''}
    $s=if($Value -is [array]){$Value -join '; '}else{[string]$Value}
    if($s -match '^[\s\p{Cf}]*[=+@-]' -or $s -match '^[\t\r\n]'){return "'"+$s}
    $s
}
function Export-CMCsv {
    param([object[]]$Rows,[string[]]$Columns,[string]$Path)
    if(-not $Rows.Count){('"' + ($Columns -join '","') + '"')|Set-Content -LiteralPath $Path -Encoding utf8;return}
    $Rows|ForEach-Object {$r=[ordered]@{};foreach($key in $Columns){$r[$key]=Protect-CMCsv $_.$key};[pscustomobject]$r}|Export-Csv -LiteralPath $Path -Encoding utf8 -NoTypeInformation
}
function New-CMHtml {
    param($A,[string]$Lang)
    $pt=$Lang -eq 'pt-BR';$s=$A.summary
    $e={param($v)if($null -eq $v){'N/A'}else{[Net.WebUtility]::HtmlEncode([string]$v)}}
    $labels=if($pt){
        @{
            title='Mapa de evidências e controles';
            note='Associações temáticas por módulo, não testes individuais dos controles dos frameworks. Não constitui conformidade, certificação, SoA ou avaliação de aplicabilidade.';
            source='Fontes presentes';
            findings='Achados únicos';
            controls='Controles candidatos';
            links='Associações';
            framework='Framework';
            control='Controle candidato';
            topic='Tema';
            review='Fila de revisão';
            fail='Desvios';
            unknown='Indeterminados';
            missing='Fontes ausentes';
            modules='Módulos relacionados';
            coverage='Cobertura decisória';
            other='English';
            scope='Escopo parcial ou completo refere-se apenas às fontes esperadas.';
            rules='Critérios de associação';
            reason='Justificativa';
            refs='Referências oficiais';
            gap='Possível lacuna';
            ev='Lacuna de evidência';
            miss='Fontes ausentes';
            pos='Apenas observações positivas';
            na='Sem observações aplicáveis'
        }
    }else{
        @{
            title='Evidence and control mapping';
            note='Module-level thematic associations, not individual framework control tests. Not a compliance, certification, SoA or applicability assessment.';
            source='Sources present';
            findings='Unique findings';
            controls='Candidate controls';
            links='Associations';
            framework='Framework';
            control='Candidate control';
            topic='Topic';
            review='Review queue';
            fail='Deviations';
            unknown='Unknown';
            missing='Missing sources';
            modules='Related modules';
            coverage='Decision coverage';
            other='Português';
            scope='Partial or complete scope concerns expected sources only.';
            rules='Association criteria';
            reason='Rationale';
            refs='Official references';
            gap='Potential gap';
            ev='Evidence gap';
            miss='Missing sources';
            pos='Positive observations only';
            na='No applicable observations'
        }
    }
    $status=@{PotentialGap=$labels.gap;EvidenceGap=$labels.ev;MissingSources=$labels.miss;PositiveObservationsOnly=$labels.pos;NoApplicableObservations=$labels.na}
    $otherLang=if($pt){'en'}else{'pt-BR'}
    $cards=@(@($labels.source,"$($s.presentModules)/$($s.expectedModules)"),@($labels.findings,$s.uniqueFindings),@($labels.controls,$s.candidateControls),@($labels.links,$s.associations),@($labels.coverage, $(if($null -eq $s.decisionCoverage){'N/A'}else{"$($s.decisionCoverage)%"})))
    $metrics=($cards|ForEach-Object {"<div class='metric'><span>$(& $e $_[0])</span><strong>$(& $e $_[1])</strong></div>"}) -join ''
    $heads=(@($labels.control,$labels.topic,$labels.review,$labels.fail,$labels.unknown,$labels.missing,$labels.modules)|ForEach-Object {"<th scope='col'>$(& $e $_)</th>"})-join ''
    $sections=foreach($fw in $script:frameworks.Keys){
        $rows=foreach($c in $A.controls|Where-Object framework -ceq $fw){
            $topic=if($pt){$c.labelPt}else{$c.labelEn}
            "<tr><td>$(& $e $c.controlId)</td><td>$(& $e $topic)</td><td><span class='tag $(& $e $c.reviewStatus)'>$(& $e $status[$c.reviewStatus])</span></td><td>$(& $e $c.fail)</td><td>$(& $e $c.unknown)</td><td>$(& $e ($c.missingModules -join '; '))</td><td>$(& $e ($c.expectedModules -join '; '))</td></tr>"
        }
        "<details open><summary>$(& $e $A.sources[$fw].version)</summary><div class='scroll'><table><thead><tr>$heads</tr></thead><tbody>$($rows -join '')</tbody></table></div></details>"
    }
    $rules=foreach($r in $A.mappingRules){
        $reason=if($pt){$r.rationalePt}else{$r.rationaleEn}
        "<tr><td>$(& $e $r.module)</td><td>$(& $e ($r.controls -join '; '))</td><td>$(& $e $reason)</td></tr>"
    }
    $refs=foreach($fw in $script:frameworks.Keys){"<li><a href='$(& $e $A.sources[$fw].url)'>$(& $e $A.sources[$fw].version)</a></li>"}
    @"
<!doctype html><html lang="$Lang"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; base-uri 'none'; form-action 'none'"><title>$($labels.title)</title><style>
*{box-sizing:border-box}body{margin:0;background:#eef3f8;color:#142338;font:15px system-ui,sans-serif}main{max-width:1320px;margin:auto;padding:24px}header{background:#152e50;color:white;border-radius:16px;padding:25px}header a{color:#addef2}header p{color:#dbe8f2;max-width:90ch}h1{font-size:clamp(23px,4vw,34px);margin:10px 0}.metrics{display:grid;grid-template-columns:repeat(auto-fit,minmax(160px,1fr));gap:12px;margin:20px 0}.metric{background:#fff;border:1px solid #d5e0ed;border-radius:12px;padding:15px}.metric strong{font-size:25px;display:block;margin-top:7px}details{border:1px solid #d5e0ed;border-radius:12px;background:#fff;margin:15px 0;padding:16px}summary{font-weight:700;font-size:19px;cursor:pointer}.scroll{overflow:auto;margin-top:12px}table{width:100%;border-collapse:collapse;min-width:780px}th,td{padding:12px;text-align:left;vertical-align:top;border-bottom:1px solid #e1e8ee;overflow-wrap:anywhere}th{background:#dce8f4}.tag{display:inline-block;border-radius:7px;padding:5px 8px;font-weight:600}.PotentialGap{background:#fee2e2;color:#991b1b}.EvidenceGap,.MissingSources{background:#fef3c7;color:#92400e}.PositiveObservationsOnly,.NoApplicableObservations{background:#e2e8f0;color:#334155}a{color:#175d85}footer{margin-top:20px}
</style></head><body><main><header><a href="mapping.$otherLang.html">$($labels.other)</a><h1>$($labels.title)</h1><p>$($labels.note)</p><p>$($labels.scope)</p><p>AD-IGT 0.24.0 | $(& $e $A.mappingRevision) | Fixture</p></header><div class="metrics">$metrics</div>$($sections -join '')<details><summary>$($labels.rules)</summary><div class="scroll"><table><thead><tr><th>$($labels.modules)</th><th>$($labels.control)</th><th>$($labels.reason)</th></tr></thead><tbody>$($rules -join '')</tbody></table></div></details><footer><p><a href="mapping.json">JSON</a> | <a href="control-summary.csv">CSV ($($labels.controls))</a> | <a href="finding-mapping.csv">CSV ($($labels.links))</a></p><p>$($labels.refs)</p><ul>$($refs -join '')</ul></footer></main></body></html>
"@
}
function Export-ADComplianceAssessment {
    [CmdletBinding()]param([Parameter(Mandatory)]$Assessment,[Parameter(Mandatory)][string]$OutputDirectory)
    $full=[IO.Path]::GetFullPath($OutputDirectory)
    if($full.StartsWith('\\') -or $full.StartsWith('//') -or (Test-Path -LiteralPath $full) -or -not (Test-Path -LiteralPath ([IO.Path]::GetDirectoryName($full)) -PathType Container)){throw 'New local output directory with existing parent required.'}
    $null=New-Item -ItemType Directory -Path $full -ErrorAction Stop
    Export-CMCsv $Assessment.associations @('framework',
        'version',
        'controlId',
        'controlKey',
        'module',
        'findingId',
        'subject',
        'status',
        'severity',
        'priorityScore',
        'evidencePriority',
        'basis',
        'sourceSha256',
        'rationaleEn',
        'rationalePt',
        'detailEn',
        'detailPt',
        'recommendationEn',
        'recommendationPt') (Join-Path $full 'finding-mapping.csv')
    Export-CMCsv $Assessment.controls @('controlKey','framework','version','controlId','labelEn','labelPt','basis','reviewStatus','expectedModules','presentModules','missingModules','sourceCoverage','total','pass','fail','unknown','notApplicable','coverage') (Join-Path $full 'control-summary.csv')
    $Assessment|ConvertTo-Json -Depth 12|Set-Content -LiteralPath (Join-Path $full 'mapping.json') -Encoding utf8
    foreach($lang in @('en','pt-BR')){New-CMHtml $Assessment $lang|Set-Content -LiteralPath (Join-Path $full "mapping.$lang.html") -Encoding utf8}
    [ordered]@{
        event='compliance_mapping_export_complete';
        utc=[DateTime]::UtcNow.ToString('o');
        mode='Fixture';
        count=$Assessment.summary.uniqueFindings;
        associations=$Assessment.summary.associations;
        status='success'
    }|ConvertTo-Json -Compress|Set-Content -LiteralPath (Join-Path $full 'audit.jsonl') -Encoding utf8
}
Export-ModuleMember -Function Get-ADComplianceAssessment,Export-ADComplianceAssessment
