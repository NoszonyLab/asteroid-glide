import QtQuick
QtObject { id: d
property int bus; property string service; property string path; property string iface; property bool signalsEnabled
property var log: []
property var swipes: [["dzień","dzieli","dzieci","dzieje"],["dobry","dobra","doby"],["samochód","samolot"]]
property int n: 0
property bool slow: false
property bool failing: false
property var held: []
property string active: ""
function typedCall(m,a,cb,err){ if (failing) { err("error","message"); return true } var v=a.map(x=>x.value); log.push(m+" "+JSON.stringify(m==="Swipe"?[v[0].length,v[1].split(";").length,v[2]]:m==="Complete"?v.slice(1):v));
 if (m==="SetLanguages") active=v[0];
 var r=null; if(m==="Languages"||m==="SetLanguages") r={installed:["en","pl"],active:active===""?["en","pl"]:[active]}; if(m==="Swipe") r=swipes[n++%swipes.length]; if(m==="Complete") r=["kotlet","kotek","kotły","kot"];
 if(slow&&m==="Swipe"){ held.push(()=>cb(JSON.stringify(r))); return true }
 if(cb) cb(r===null?undefined:JSON.stringify(r)); return true } }
