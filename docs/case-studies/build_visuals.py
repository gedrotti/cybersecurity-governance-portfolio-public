"""Generate bilingual charts directly from versioned synthetic evidence (no AD/network)."""
import argparse, hashlib, json
from pathlib import Path
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt

ROOT=Path(__file__).resolve().parents[2]
HERE=Path(__file__).resolve().parent
P='projects/'
AD='ad-identity-governance/evidence/orchestrator/summary.json'
# The selector paths are explicit and refer only to committed source evidence.
SPECS=[
 ('iam','IAM | Finding severity','IAM | Severidade dos achados',P+'iam-governance-framework/reports/validation.json',
  [('Critical / Crítica','findings_by_severity.Critical','#a34b39'),('High / Alta','findings_by_severity.High','#c27a39'),('Medium / Média','findings_by_severity.Medium','#547f8b')]),
 ('access-review','Access review | Recorded decisions','Revisão de acessos | Decisões registradas',P+'access-review-automation/reports/sample/summary.json',
  [('Retain / Manter','decisions.RETAIN','#317563'),('Revoke / Revogar','decisions.REVOKE','#a34b39'),('Investigate / Investigar','decisions.INVESTIGATE','#c27a39'),('Pending / Pendente','decisions.PENDING','#7d8587')]),
 ('iso27001','ISO 27001 | Assessment scope','ISO 27001 | Escopo da avaliação',P+'iso27001-gap-assessment/reports/sample/summary.json',
  [('Assessed / Avaliadas','assessed','#317563'),('Unknown / Desconhecidas','unknown','#c27a39'),('Excluded / Excluídas','excluded','#7d8587')]),
 ('risk-dashboard','Cybersecurity risk | Priority','Risco de cibersegurança | Prioridade',P+'cybersecurity-risk-dashboard/reports/sample/summary.json',
  [('Critical / Crítica','priority.Critical','#a34b39'),('High / Alta','priority.High','#c27a39'),('Medium / Média','priority.Medium','#547f8b'),('Low / Baixa','priority.Low','#317563')]),
 ('third-party','Supplier assessment | Recommendations','Avaliação de fornecedores | Recomendações',P+'third-party-risk-assessment/reports/sample/summary.json',
  [('Conditional review / Revisão condicional','recommendations.Conditional review','#c27a39'),('Hold or escalate / Reter ou escalar','recommendations.Hold / escalate','#a34b39'),('Eligible for review / Elegível à revisão','recommendations.Eligible for approval review','#317563')]),
 ('nis2','NIS2 | Selected check status','NIS2 | Estado das verificações selecionadas',P+'nis2-compliance-assessment/reports/sample/summary.json',
  [('Supported / Sustentada','counts.Supported','#317563'),('Partial / Parcial','counts.Partial','#c27a39'),('Gap / Lacuna','counts.Gap','#a34b39'),('Unknown / Desconhecida','counts.Unknown','#7d8587')]),
 ('dora','DORA | Selected check status','DORA | Estado das verificações selecionadas',P+'dora-compliance-framework/reports/sample/summary.json',
  [('Supported / Sustentada','counts.Supported','#317563'),('Partial / Parcial','counts.Partial','#c27a39'),('Gap / Lacuna','counts.Gap','#a34b39'),('Unknown / Desconhecida','counts.Unknown','#7d8587')]),
 ('ad-toolkit','AD governance | Observation status','Governança AD | Estado das observações',AD,
  [('Pass / Aprovada','full.summary.pass','#317563'),('Fail / Falha','full.summary.fail','#a34b39'),('Unknown / Desconhecida','full.summary.unknown','#c27a39'),('Not applicable / Não aplicável','full.summary.notApplicable','#7d8587')])
]
def value(x,key):
 for k in key.split('.'): x=x[k]
 assert isinstance(x,int) and x>=0
 return x
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def generate(out,preview=None):
 out.mkdir(parents=True,exist_ok=True)
 if preview:preview.mkdir(parents=True,exist_ok=True)
 plt.rcParams.update({'font.family':'DejaVu Sans','svg.fonttype':'none','svg.hashsalt':'governance-case-studies-v1','text.color':'#142b30','axes.labelcolor':'#142b30','xtick.color':'#385358'})
 entries=[]
 for slug,en,pt,src,rows in SPECS:
  data=json.loads((ROOT/src).read_text(encoding='utf-8'))
  if src==AD:assert data['realADAccess'] is False
  else:assert data.get('synthetic',True) is True
  vals=[value(data,k) for label,k,color in rows]
  fig,ax=plt.subplots(figsize=(10,4.4),dpi=140)
  fig.patch.set_facecolor('#f5f4ef');ax.set_facecolor('#f5f4ef')
  fig.subplots_adjust(left=.43,right=.92,top=.72,bottom=.24)
  fig.text(.055,.92,en,fontsize=19,weight='bold')
  fig.text(.055,.84,pt,fontsize=12,color='#385358')
  fig.text(.055,.13,f'Total: {sum(vals):,}'.replace(',',' '),fontsize=13,weight='bold')
  fig.text(.055,.065,'Synthetic records only / Apenas registros sintéticos',fontsize=10,color='#385358')
  bars=ax.barh(range(len(rows)),vals,color=[c for _,_,c in rows],height=.61)
  ax.set_yticks(range(len(rows)),[l for l,_,_ in rows],fontsize=10);ax.invert_yaxis()
  ax.set_xlim(0,max(vals)*1.25 if max(vals)>0 else 1)
  ax.set_xticks([]);ax.tick_params(axis='y',length=0,pad=10)
  for spine in ax.spines.values():spine.set_visible(False)
  for bar,v in zip(bars,vals):
   ax.text(bar.get_width()+max(vals)*.025,bar.get_y()+bar.get_height()/2,str(v),ha='left',va='center',fontsize=12,weight='bold')
  dest=out/(slug+'.svg')
  fig.savefig(dest,format='svg',metadata={'Date':None,'Title':en+' / '+pt,'Description':'Synthetic counts: '+', '.join(f'{l}: {v}' for (l,_,_),v in zip(rows,vals))})
  if preview:fig.savefig(preview/(slug+'.png'),format='png',dpi=100)
  plt.close(fig)
  entries.append({'id':slug,'source':src,'source_sha256':sha(ROOT/src),'chart':'visuals/'+dest.name,'chart_sha256':sha(dest),'total':sum(vals),'series':[{'label':l,'selector':k,'value':v} for (l,k,_),v in zip(rows,vals)]})
 return {'schema_version':1,'source_edition':'historical synthetic source','synthetic_only':True,'charts':entries}
if __name__=='__main__':
 parser=argparse.ArgumentParser();parser.add_argument('--out',type=Path,default=HERE/'visuals');parser.add_argument('--preview',type=Path)
 args=parser.parse_args()
 manifest=generate(args.out,args.preview)
 (args.out.parent/'visual-manifest.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
 print(f"Generated {len(manifest['charts'])} charts from committed JSON sources.")
