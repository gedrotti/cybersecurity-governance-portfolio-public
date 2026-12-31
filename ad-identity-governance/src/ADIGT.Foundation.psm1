Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Assert-ExactKeys {
    param([System.Collections.IDictionary]$Object, [string[]]$Keys)
    if ($null -eq $Object -or $Object.Count -ne $Keys.Count) { throw 'Invalid object keys.' }
    foreach ($key in $Keys) { if (-not $Object.Contains($key)) { throw "Missing key: $key" } }
}

function Read-ADIGTConfig {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$Path)
    $config = Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json -AsHashtable -ErrorAction Stop
    Assert-ExactKeys $config @('schemaVersion','mode','domain','language','severityWeights')
    if ($config.schemaVersion -isnot [long] -and $config.schemaVersion -isnot [int]) { throw 'Invalid schema version type.' }
    if ($config.schemaVersion -ne 1 -or $config.mode -cne 'Fixture' -or $config.domain -cne 'corp.example.com') { throw 'Only the synthetic fixture scope is supported.' }
    if ($config.language -cnotin @('en','pt-BR')) { throw 'Unsupported language.' }
    Assert-ExactKeys $config.severityWeights @('Critical','High','Medium','Low')
    $previous = 101
    foreach ($level in @('Critical','High','Medium','Low')) {
        $weight = $config.severityWeights[$level]
        if (($weight -isnot [int] -and $weight -isnot [long]) -or $weight -lt 1 -or $weight -ge $previous) { throw 'Weights must be descending integers from 1 to 100.' }
        $previous = $weight
    }
    $config
}

function Read-ADIGTFindings {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$Path)
    $raw = Get-Content -LiteralPath $Path -Raw
    if (-not $raw.TrimStart().StartsWith('[')) { throw 'Expected a JSON array.' }
    $rows = ConvertFrom-Json -InputObject $raw -AsHashtable -NoEnumerate
    $keys = @('id','module','subject','status','severity','detailEn','detailPt','recommendationEn','recommendationPt')
    $seen = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($row in $rows) {
        Assert-ExactKeys $row $keys
        foreach ($key in $keys) {
            if ($row[$key] -isnot [string] -or [string]::IsNullOrWhiteSpace($row[$key]) -or $row[$key].Length -gt 2000) { throw "Invalid text field: $key" }
        }
        if ($row.id -cnotmatch '^DEMO-[0-9]{3,8}$' -or $row.subject -cnotmatch '^LAB-[A-Z0-9-]+$' -or $row.module -cne 'foundation-demo') { throw 'Fixture identifiers only.' }
        if (-not $seen.Add($row.id)) { throw 'Duplicate finding ID.' }
        if ($row.status -cnotin @('Pass','Fail','Unknown','NotApplicable') -or $row.severity -cnotin @('Critical','High','Medium','Low')) { throw 'Invalid finding classification.' }
        [pscustomobject]$row
    }
}

function Get-ADIGTSummary {
    [CmdletBinding()]
    param([Parameter(Mandatory)][AllowEmptyCollection()][object[]]$Findings)
    $pass = @($Findings | Where-Object status -eq 'Pass').Count
    $fail = @($Findings | Where-Object status -eq 'Fail').Count
    $unknown = @($Findings | Where-Object status -eq 'Unknown').Count
    $na = @($Findings | Where-Object status -eq 'NotApplicable').Count
    $applicable = $pass + $fail + $unknown
    $decided = $pass + $fail
    [pscustomobject]@{
        total = $Findings.Count; pass = $pass; fail = $fail; unknown = $unknown; notApplicable = $na
        coverage = if ($applicable) {[math]::Round(100 * $decided / $applicable, 2)} else {$null}
        passAmongDecided = if ($decided) {[math]::Round(100 * $pass / $decided, 2)} else {$null}
    }
}

function Protect-ADIGTCsvCell {
    param([string]$Value)
    if ($Value -match '^[\s\p{Cf}]*[=+@-]' -or $Value -match '^[\t\r\n]') { return "'" + $Value }
    $Value
}

function New-ADIGTHtml {
    param([object[]]$Findings, [object]$Summary, [string]$Language, [string]$ReportKind, [string]$Mode, [string]$Domain)
    $pt = $Language -eq 'pt-BR'
    $title = if ($pt) {'Auditoria de governança de identidades'} else {'Identity governance audit'}
    $note = if ($pt) {'Dados fictícios. Nenhuma conexão ao AD. Resultados desconhecidos não são conformidade.'} else {'Synthetic data. No AD connection. Unknown results are not compliance.'}
    if ($ReportKind -eq 'PrivilegedAccess') {
        $title = if ($pt) {'Auditoria de contas privilegiadas'} else {'Privileged account audit'}
        $note = if ($Mode -eq 'Fixture') {
            if ($pt) {'Dados fictícios. Nenhuma conexão ao AD. Avaliação restrita a associações diretas e grupo primário configurados.'} else {'Synthetic data. No AD connection. Assessment limited to configured direct and primary group memberships.'}
        } else {
            if ($pt) {'Coleta em laboratório autorizado. Avaliação limitada a grupos diretos e primários configurados. Evidência sensível: não publicar.'} else {'Authorized lab collection. Limited to configured direct and primary groups. Sensitive evidence: do not publish.'}
        }
    }
    if ($ReportKind -eq 'NestedGroups') {
        $title = if ($pt) {'Auditoria de grupos aninhados'} else {'Nested group audit'}
        $note = if ($Mode -eq 'Fixture') {
            if ($pt) {'Dados fictícios. Nenhuma conexão ao AD. Caminhos de segurança observados, não acesso efetivo.'} else {'Synthetic data. No AD connection. Observed security membership paths, not effective access.'}
        } else {
            if ($pt) {'Laboratório autorizado. Caminhos observados, não acesso efetivo. Evidência sensível: não publicar.'} else {'Authorized lab. Observed paths, not effective access. Sensitive evidence: do not publish.'}
        }
    }
    if ($ReportKind -eq 'AdminSDHolder') {
        $title = if ($pt) {'Auditoria AdminSDHolder'} else {'AdminSDHolder audit'}
        $note = if ($Mode -eq 'Fixture') {
            if ($pt) {'Dados fictícios. Nenhuma conexão ao AD. Indicadores de proteção e desvios para revisão humana.'} else {'Synthetic data. No AD connection. Protection indicators and deviations for human review.'}
        } else {
            if ($pt) {'Laboratório autorizado. Evidência sensível: não publicar. Sem alterações de ACL.'} else {'Authorized lab. Sensitive evidence: do not publish. No ACL changes.'}
        }
    }
    if ($ReportKind -eq 'Delegation') {
        $title = if ($pt) {'Auditoria de delegações AD'} else {'AD delegation audit'}
        $note = if ($Mode -eq 'Fixture') {
            if ($pt) {'Dados fictícios. Comparação de ACEs e política, não acesso efetivo.'} else {'Synthetic data. ACE policy comparison, not effective access.'}
        } else {
            if ($pt) {'Laboratório autorizado. Evidência sensível: não publicar. Sem alterações de ACL.'} else {'Authorized lab. Sensitive evidence: do not publish. No ACL changes.'}
        }
    }
    if ($ReportKind -eq 'InactiveAccounts') {
        $title = if ($pt) {'Auditoria de contas inativas'} else {'Inactive account audit'}
        $note = if ($Mode -eq 'Fixture') {
            if ($pt) {'Dados fictícios. Indicadores de inatividade, não prova de ausência de logon.'} else {'Synthetic data. Inactivity indicators, not proof of no logon.'}
        } else {
            if ($pt) {'Laboratório autorizado. Evidência sensível: não publicar. Coleta de um DC, sem alterações.'} else {'Authorized lab. Sensitive evidence: do not publish. One DC, no changes.'}
        }
    }
    if ($ReportKind -eq 'OrphanAccounts') {
        $title = if ($pt) {'Auditoria de contas órfãs'} else {'Orphan account audit'}
        $note = if ($Mode -eq 'Fixture') {
            if ($pt) {'Dados fictícios. Indicadores de responsabilidade e vínculo, não prova de conta órfã.'} else {'Synthetic data. Ownership and linkage indicators, not proof of orphaned identity.'}
        } else {
            if ($pt) {'Laboratório autorizado. Evidência sensível: não publicar. Coleta delimitada, sem alterações.'} else {'Authorized lab. Sensitive evidence: do not publish. Scoped collection, no changes.'}
        }
    }
    if ($ReportKind -eq 'DisabledAccountAccess') {
        $title = if ($pt) {'Auditoria de acesso residual de contas desabilitadas'} else {'Disabled account residual access audit'}
        $note = if ($Mode -eq 'Fixture') {
            if ($pt) {'Dados fictícios. Associações e Allows observados, não acesso efetivo.'} else {'Synthetic data. Observed assignments and allows, not effective access.'}
        } else {
            if ($pt) {'Laboratório autorizado. Evidência sensível: não publicar. Sem alterações.'} else {'Authorized lab. Sensitive evidence: do not publish. No changes.'}
        }
    }
    if ($ReportKind -eq 'ServiceAccounts') {
        $title = if ($pt) {'Auditoria de contas de serviço'} else {'Service account audit'}
        $note = if ($Mode -eq 'Fixture') {
            if ($pt) {'Dados fictícios. Indicadores de governança, sem comprovação de uso ou acesso efetivo.'} else {'Synthetic data. Governance indicators, not proof of service use or effective access.'}
        } else {
            if ($pt) {'Laboratório autorizado. Evidência sensível: não publicar. Sem leitura de segredos ou alterações.'} else {'Authorized lab. Sensitive evidence: do not publish. No secrets read or changes.'}
        }
    }
    if ($ReportKind -eq 'IdentityLifecycle') {
        $title = if ($pt) {'Auditoria do ciclo de vida de identidades'} else {'Identity lifecycle audit'}
        $note = if ($Mode -eq 'Fixture') {
            if ($pt) {'Dados fictícios. Reconciliação JML, não comprovação de acesso efetivo.'} else {'Synthetic data. JML reconciliation, not proof of effective access.'}
        } else {
            if ($pt) {'Laboratório autorizado. Evidência sensível: não publicar. Sem alterações.'} else {'Authorized lab. Sensitive evidence: do not publish. No changes.'}
        }
    }
    if ($ReportKind -eq 'AccessReview') {
        $title = if ($pt) {'Revisão e recertificação de acessos'} else {'Access review and recertification'}
        $note = if ($Mode -eq 'Fixture') {
            if ($pt) {'Dados fictícios. Decisões e propostas de revisão, não comprovação de acesso efetivo ou revogação.'} else {'Synthetic data. Review decisions and proposals, not proof of effective access or revocation.'}
        } else {
            if ($pt) {'Laboratório autorizado. Evidência sensível: não publicar. Sem alterações.'} else {'Authorized lab. Sensitive evidence: do not publish. No changes.'}
        }
    }
    if ($ReportKind -eq 'CrossDepartment') {
        $title = if ($pt) {'Auditoria de acessos entre departamentos'} else {'Cross-department access audit'}
        $note = if ($Mode -eq 'Fixture') {
            if ($pt) {'Dados fictícios. Associações diretas e primárias observadas; não comprovam acesso efetivo. Exceções exigem validação independente.'} else {'Synthetic data. Observed direct and primary memberships, not effective access. Exceptions require independent validation.'}
        } else {
            if ($pt) {'Laboratório autorizado. Cobertura não comprovada; evidência sensível. Sem alterações.'} else {'Authorized lab. Coverage unverified; sensitive evidence. No changes.'}
        }
    }
    if ($ReportKind -eq 'SoD') {
        $title = if ($pt) {'Auditoria de segregação de funções'} else {'Segregation of duties audit'}
        $note = if ($Mode -eq 'Fixture') {
            if ($pt) {
                'Dados fictícios. Pares de associações por pessoa, não acesso efetivo. Exceções e controles compensatórios exigem validação independente.'
            } else {
                'Synthetic data. Membership pairs per person, not effective access. Exceptions and compensating controls require independent validation.'
            }
        } else {
            if ($pt) {'Laboratório autorizado. Cobertura não comprovada; evidência sensível. Sem alterações.'} else {'Authorized lab. Coverage unverified; sensitive evidence. No changes.'}
        }
    }
    if ($ReportKind -eq 'EmptyGroups') {
        $title = if ($pt) {'Auditoria de grupos vazios'} else {'Empty group audit'}
        $note = if ($Mode -eq 'Fixture') {
            if ($pt) {'Dados fictícios. Grupo vazio não significa obsoleto ou seguro para excluir. Apenas propostas de revisão.'} else {'Synthetic data. An empty group is not necessarily obsolete or safe to delete. Review proposals only.'}
        } else {
            if ($pt) {'Laboratório autorizado. Cobertura não comprovada; contagens observadas podem ser parciais. Sem alterações.'} else {'Authorized lab. Coverage unverified; observed counts may be partial. No changes.'}
        }
    }
    if ($ReportKind -eq 'GroupOwnership') {
        $title = if ($pt) {'Auditoria de responsáveis por grupos'} else {'Group ownership audit'}
        $note = if ($pt) {'Responsabilidade observada não equivale a autoridade delegada. Evidência fictícia ou laboratório de cobertura não comprovada. Sem alterações.'} else {'Observed ownership is not delegated authority. Synthetic or coverage-unverified lab evidence. No changes.'}
    }
    if ($ReportKind -eq 'OUCompliance') {
        $title = if ($pt) {'Auditoria de classificação em OUs'} else {'OU placement compliance audit'}
        $note = if ($pt) {
            'Posicionamento não comprova aplicação de GPO ou acesso efetivo. Evidência fictícia ou laboratório não comprovado. Sem movimentação automática.'
        } else {
            'Placement does not prove GPO application or effective access. Synthetic or coverage-unverified lab evidence. No automatic moves.'
        }
    }
    if ($ReportKind -eq 'NTFSAudit') {
        $title = if ($pt) {'Auditoria de permissões NTFS'} else {'NTFS permissions audit'}
        $note = if ($pt) {'Evidência de pasta e ACE, não acesso efetivo. Dados fictícios ou laboratório não comprovado. Sem alterações.'} else {'Folder and ACE evidence, not effective access. Synthetic or coverage-unverified lab data. No changes.'}
    }
    if ($ReportKind -eq 'SharePermissions') {
        $title = if ($pt) {'Auditoria de permissões SMB'} else {'SMB share permissions audit'}
        $note = if ($pt) {
            'Evidência de compartilhamento e comparação NTFS do mesmo SID, não acesso efetivo. Dados fictícios ou laboratório não comprovado. Sem alterações.'
        } else {
            'Share evidence and same-SID NTFS comparison, not effective access. Synthetic or coverage-unverified lab evidence. No changes.'
        }
    }
    if ($ReportKind -eq 'PasswordCompliance') {
        $title = if ($pt) {'Auditoria de políticas de senha AD'} else {'AD password policy audit'}
        $note = if ($pt) {
            'Somente metadados de política e contas. Nenhuma senha, hash ou tentativa de autenticação. Dados fictícios ou laboratório não comprovado; sem alterações.'
        } else {
            'Policy and account metadata only. No passwords, hashes or authentication attempts. Synthetic or coverage-unverified lab evidence; no changes.'
        }
    }
    if ($ReportKind -eq 'GPOAudit') {
        $title = if ($pt) {'Auditoria de governança de GPOs'} else {'GPO governance audit'}
        $note = if ($pt) {
            'Metadados e configurações explícitas de GPO; não prova de aplicação em endpoints. Dados fictícios ou laboratório não comprovado; sem alterações.'
        } else {
            'GPO metadata and specified settings; not proof of endpoint application. Synthetic or coverage-unverified lab evidence; no changes.'
        }
    }
    if ($ReportKind -eq 'ComputerCompliance') {
        $title = if ($pt) {'Auditoria de conformidade de computadores AD'} else {'AD computer compliance audit'}
        $note = if ($pt) {'Metadados do AD, não conformidade real de endpoints. Dados fictícios ou laboratório não comprovado; sem alterações.'} else {'AD metadata, not actual endpoint compliance. Synthetic or coverage-unverified lab evidence; no changes.'}
    }
    if ($ReportKind -eq 'DCHealth') {
        $title = if ($pt) {'Diagnóstico de controladores de domínio'} else {'Domain controller health audit'}
        $note = if ($pt) {'Auditoria pontual, somente leitura; dados fictícios ou laboratório não comprovado. Não equivale à validação operacional.'} else {'Point-in-time, read-only audit; synthetic or coverage-unverified lab data. Not operational certification.'}
    }
    $safeDomain = [System.Net.WebUtility]::HtmlEncode($Domain)
    $meta = if ($ReportKind -eq 'DCHealth') {
        'DC HEALTH'
    } elseif ($ReportKind -eq 'ComputerCompliance') {
        'COMPUTER COMPLIANCE'
    } elseif ($ReportKind -eq 'GPOAudit') {
        'GPO GOVERNANCE'
    } elseif ($ReportKind -eq 'PasswordCompliance') {
        'PASSWORD POLICY'
    } elseif ($ReportKind -eq 'SharePermissions') {
        'SMB AUDIT'
    } elseif ($ReportKind -eq 'NTFSAudit') {
        'NTFS AUDIT'
    } elseif ($ReportKind -eq 'OUCompliance') {
        'OU COMPLIANCE'
    } elseif ($ReportKind -eq 'GroupOwnership') {
        'GROUP OWNERSHIP'
    } elseif ($ReportKind -eq 'EmptyGroups') {
        'EMPTY GROUPS'
    } elseif ($ReportKind -eq 'SoD') {
        'SEGREGATION OF DUTIES'
    } elseif ($ReportKind -eq 'CrossDepartment') {
        'CROSS DEPARTMENT'
    } elseif ($ReportKind -eq 'AccessReview') {
        'ACCESS REVIEW'
    } elseif ($ReportKind -eq 'IdentityLifecycle') {
        'IDENTITY LIFECYCLE'
    } elseif ($ReportKind -eq 'ServiceAccounts') {
        'SERVICE ACCOUNTS'
    } elseif ($ReportKind -eq 'DisabledAccountAccess') {
        'DISABLED ACCOUNT ACCESS'
    } elseif ($ReportKind -eq 'OrphanAccounts') {
        'ORPHAN ACCOUNTS'
    } elseif ($ReportKind -eq 'InactiveAccounts') {
        'INACTIVE ACCOUNTS'
    } elseif ($ReportKind -eq 'Delegation') {
        'DELEGATION'
    } elseif ($ReportKind -eq 'AdminSDHolder') {
        'ADMINSDHOLDER'
    } elseif ($ReportKind -eq 'NestedGroups') {
        'NESTED GROUPS'
    } elseif ($ReportKind -eq 'PrivilegedAccess') {
        'PRIVILEGED ACCESS'
    } else {
        'FOUNDATION'
    }
    $modeLabel = $Mode.ToUpperInvariant()
    $version = if ($ReportKind -eq 'DCHealth') {
        '0.22.0'
    } elseif ($ReportKind -eq 'ComputerCompliance') {
        '0.21.0'
    } elseif ($ReportKind -eq 'GPOAudit') {
        '0.20.0'
    } elseif ($ReportKind -eq 'PasswordCompliance') {
        '0.19.0'
    } elseif ($ReportKind -eq 'SharePermissions') {
        '0.18.0'
    } elseif ($ReportKind -eq 'NTFSAudit') {
        '0.17.0'
    } elseif ($ReportKind -eq 'OUCompliance') {
        '0.16.0'
    } elseif ($ReportKind -eq 'GroupOwnership') {
        '0.15.0'
    } elseif ($ReportKind -eq 'EmptyGroups') {
        '0.14.0'
    } elseif ($ReportKind -eq 'SoD') {
        '0.13.0'
    } elseif ($ReportKind -eq 'CrossDepartment') {
        '0.12.0'
    } elseif ($ReportKind -eq 'AccessReview') {
        '0.11.0'
    } elseif ($ReportKind -eq 'IdentityLifecycle') {
        '0.10.0'
    } elseif ($ReportKind -eq 'ServiceAccounts') {
        '0.9.0'
    } elseif ($ReportKind -eq 'DisabledAccountAccess') {
        '0.8.0'
    } elseif ($ReportKind -eq 'OrphanAccounts') {
        '0.7.0'
    } elseif ($ReportKind -eq 'InactiveAccounts') {
        '0.6.0'
    } elseif ($ReportKind -eq 'Delegation') {
        '0.5.0'
    } elseif ($ReportKind -eq 'AdminSDHolder') {
        '0.4.0'
    } elseif ($ReportKind -eq 'NestedGroups') {
        '0.3.0'
    } elseif ($ReportKind -eq 'PrivilegedAccess') {
        '0.2.0'
    } else {
        '0.1.0'
    }
    $labels = if ($pt) {@('Total','Aprovado','Falha','Desconhecido','Não aplicável','Cobertura','Aprovados entre decididos')} else {@('Total','Pass','Fail','Unknown','Not applicable','Coverage','Pass among decided')}
    $head = if ($pt) {@('ID','Objeto','Status','Criticidade','Evidência','Recomendação')} else {@('ID','Subject','Status','Severity','Evidence','Recommendation')}
    $values = @($Summary.total,$Summary.pass,$Summary.fail,$Summary.unknown,$Summary.notApplicable,
        $(if ($null -eq $Summary.coverage) {'N/A'} else {"$($Summary.coverage)%"}),
        $(if ($null -eq $Summary.passAmongDecided) {'N/A'} else {"$($Summary.passAmongDecided)%"}))
    $encode = {param($v) [System.Net.WebUtility]::HtmlEncode([string]$v)}
    $cards = for ($i=0; $i -lt $labels.Count; $i++) {"<div class='metric'><span>$(& $encode $labels[$i])</span><strong>$(& $encode $values[$i])</strong></div>"}
    $headers = ($head | ForEach-Object {"<th scope='col'>$(& $encode $_)</th>"}) -join ''
    $rows = foreach ($f in $Findings) {
        $statusLabel = if ($pt) {@{Pass='Aprovado';Fail='Falha';Unknown='Desconhecido';NotApplicable='Não aplicável'}[$f.status]} else {$f.status}
        $severityLabel = if ($pt) {@{Critical='Crítica';High='Alta';Medium='Média';Low='Baixa'}[$f.severity]} else {$f.severity}
        $detail = if ($pt) {$f.detailPt} else {$f.detailEn}
        $recommendation = if ($pt) {$f.recommendationPt} else {$f.recommendationEn}
        "<tr><td>$(& $encode $f.id)</td><td>$(& $encode $f.subject)</td><td><span class='tag $(& $encode $f.status)'>$(& $encode $statusLabel)</span></td><td>$(& $encode $severityLabel)</td><td>$(& $encode $detail)</td><td>$(& $encode $recommendation)</td></tr>"
    }
    @"
<!doctype html>
<html lang="$Language"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; base-uri 'none'; form-action 'none'">
<title>$title</title><style>
*{box-sizing:border-box}body{margin:0;background:#eef3f8;color:#142338;font:16px system-ui,sans-serif}main{max-width:1200px;margin:auto;padding:32px 20px}header{background:#152e50;color:white;border-radius:16px;padding:26px}h1{margin:8px 0;font-size:clamp(23px,4vw,34px)}header p{color:#d7e4f2;max-width:75ch}.meta{letter-spacing:.08em;font-size:12px;color:#93d5e7}.metrics{display:grid;grid-template-columns:repeat(auto-fit,minmax(145px,1fr));gap:12px;margin:22px 0}.metric{background:white;border:1px solid #d6e1eb;border-radius:12px;padding:16px}.metric span{display:block;font-size:13px;color:#43566d}.metric strong{font-size:26px;display:block;margin-top:7px}.table{overflow:auto;background:white;border:1px solid #d6e1eb;border-radius:12px}table{width:100%;border-collapse:collapse;min-width:740px}th,td{text-align:left;padding:14px;vertical-align:top;border-bottom:1px solid #e1e8ee}th{background:#dce8f4;font-size:13px}.tag{display:inline-block;padding:4px 9px;border-radius:8px;font-weight:700;font-size:13px;white-space:nowrap}.Pass{background:#dcfce7;color:#166534}.Fail{background:#fee2e2;color:#991b1b}.Unknown{background:#fef3c7;color:#92400e}.NotApplicable{background:#e2e8f0;color:#334155}footer{font-size:13px;color:#43566d;margin-top:20px}
</style></head><body><main><header><div class="meta">AD-IGT / $meta / $modeLabel</div><h1>$title</h1><p>$note</p></header><section class="metrics">$($cards -join '')</section><div class="table"><table><thead><tr>$headers</tr></thead><tbody>$($rows -join '')</tbody></table></div><footer>$safeDomain | AD-IGT v$version</footer></main></body></html>
"@
}

function Export-ADIGTEvidence {
    [CmdletBinding()]
    param([Parameter(Mandatory)][AllowEmptyCollection()][object[]]$Findings,
          [Parameter(Mandatory)][string]$OutputDirectory,
          [Parameter(Mandatory)][System.Collections.IDictionary]$Config,
          [ValidateSet('Foundation',
              'PrivilegedAccess',
              'NestedGroups',
              'AdminSDHolder',
              'Delegation',
              'InactiveAccounts',
              'OrphanAccounts',
              'DisabledAccountAccess',
              'ServiceAccounts',
              'IdentityLifecycle',
              'AccessReview',
              'CrossDepartment',
              'SoD',
              'EmptyGroups',
              'GroupOwnership',
              'OUCompliance',
              'NTFSAudit',
              'SharePermissions',
              'PasswordCompliance',
              'GPOAudit',
              'ComputerCompliance',
              'DCHealth')][string]$ReportKind = 'Foundation')
    if ($Config.mode -ceq 'Fixture') {
        if ($Config.domain -cne 'corp.example.com') { throw 'Invalid fixture domain.' }
    } elseif ($Config.mode -ceq 'AuthorizedLab' -and
        $ReportKind -in @('PrivilegedAccess',
        'NestedGroups',
        'AdminSDHolder',
        'Delegation',
        'InactiveAccounts',
        'OrphanAccounts',
        'DisabledAccountAccess',
        'ServiceAccounts',
        'IdentityLifecycle',
        'AccessReview',
        'CrossDepartment',
        'SoD',
        'EmptyGroups',
        'GroupOwnership',
        'OUCompliance',
        'NTFSAudit',
        'SharePermissions',
        'PasswordCompliance',
        'GPOAudit',
        'ComputerCompliance',
        'DCHealth')) {
        if ($Config.domain -notmatch '^[a-z0-9](?:[a-z0-9.-]*[a-z0-9])?\.[a-z0-9]+$') { throw 'Invalid lab domain.' }
    } else { throw 'Unsupported report scope.' }
    $full = [System.IO.Path]::GetFullPath($OutputDirectory)
    if (Test-Path -LiteralPath $full) { throw 'Output directory must not already exist.' }
    $parent = [System.IO.Path]::GetDirectoryName($full)
    if (-not (Test-Path -LiteralPath $parent -PathType Container)) { throw 'Output parent must exist.' }
    $summary = Get-ADIGTSummary -Findings $Findings
    $null = New-Item -ItemType Directory -Path $full -ErrorAction Stop
    $export = @($Findings | ForEach-Object {
        $r = [ordered]@{}
        foreach ($prop in $_.PSObject.Properties) {$r[$prop.Name] = Protect-ADIGTCsvCell ([string]$prop.Value)}
        [pscustomobject]$r
    })
    $json = [ordered]@{schemaVersion=1; mode=$Config.mode; domain=$Config.domain; summary=$summary; findings=@($Findings)}
    ConvertTo-Json -InputObject $json -Depth 8 | Set-Content -LiteralPath (Join-Path $full 'evidence.json') -Encoding utf8
    if ($export.Count) {$export | Export-Csv -LiteralPath (Join-Path $full 'findings.csv') -NoTypeInformation -Encoding utf8}
    else {'"id","module","subject","status","severity","detailEn","detailPt","recommendationEn","recommendationPt"' | Set-Content -LiteralPath (Join-Path $full 'findings.csv') -Encoding utf8}
    foreach ($lang in @('en','pt-BR')) {
        New-ADIGTHtml -Findings $Findings -Summary $summary -Language $lang -ReportKind $ReportKind -Mode $Config.mode -Domain $Config.domain | Set-Content -LiteralPath (Join-Path $full "report.$lang.html") -Encoding utf8
    }
    [ordered]@{
        event=$(if ($Config.mode -eq 'Fixture') {
            'fixture_export_complete'
        } else {
            'lab_export_complete'
        });
        utc=[DateTime]::UtcNow.ToString('o');
        mode=$Config.mode;
        count=$Findings.Count;
        status='success'
    } | ConvertTo-Json -Compress | Set-Content -LiteralPath (Join-Path $full 'audit.jsonl') -Encoding utf8
    $summary
}
Export-ModuleMember -Function Read-ADIGTConfig,Read-ADIGTFindings,Get-ADIGTSummary,Export-ADIGTEvidence
