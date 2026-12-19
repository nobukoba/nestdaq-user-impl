const w=new WebSocket("ws://127.0.0.1:18086/daq-webctl")
const n=+process.argv[2]
setTimeout(()=>process.exit(2),7000)
w.onmessage=({data})=>{
 if(!data.startsWith('{'))return;
 const a=JSON.parse(data)
 if(!a.services?.length||a.services[0].n_instances===undefined)return;
 if(a.services.reduce((s,x)=>s+Number(x.n_instances),0)!==n)return
 console.log('SUMMARY',a.services.map(x=>x.service+'='+x.n_instances).join(' '))
 if(n>12&&['STFB','Sampler'].some(name=>!a.services.some(x=>x.service===name&&+x.n_instances===6)))process.exit(3)
 w.close();setTimeout(()=>process.exit(0),150)
}
