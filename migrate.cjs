// Import only validated data. Never execute an older installation's code.
const fs=require('node:fs'),p=require('node:path'),os=require('node:os')
const {restore,valid}=require('./Phone/restore.cjs')
const dest=p.join(process.env.LOCALAPPDATA,'PocketLens','Profile')
const old=process.argv[2]||''
async function migrate(){
 fs.mkdirSync(dest,{recursive:true})
 const prev=old&&p.isAbsolute(old)&&!old.startsWith('\\\\')&&fs.existsSync(p.join(old,'Launch.vbs'))?old:null
 if(prev){
  fs.writeFileSync(p.join(dest,'legacy'),'1')
  const config=valid(prev)
  if(config&&!fs.existsSync(p.join(dest,'group.json')))fs.writeFileSync(p.join(dest,'group.json'),JSON.stringify(config),{flag:'wx'})
  try{
   const settings=JSON.parse(fs.readFileSync(p.join(prev,'..','.lens-updates','state.json'),'utf8'))
   if(settings.auto===false&&!fs.existsSync('.lens-updates/state.json'))await require('./updater.cjs').action('auto',false)
  }catch{}
 }
 if(!valid(dest))await restore(dest,['Downloads','Desktop','Documents'].map(k=>p.join(os.homedir(),k)),async()=>-1)
}
migrate().catch(()=>{process.exitCode=1})
