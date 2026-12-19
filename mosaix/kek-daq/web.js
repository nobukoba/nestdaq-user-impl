const w=new WebSocket("ws://127.0.0.1:18086/daq-webctl");
setTimeout(()=>process.exit(2),4000)
w.onopen=()=>{for(let value of process.argv.slice(2)) w.send(JSON.stringify({command:"redis-publish",value,services:["all"],instances:["all"]}));setTimeout(()=>w.close(),350)}
w.onclose=()=>process.exit(0)
w.onerror=()=>process.exit(1)
