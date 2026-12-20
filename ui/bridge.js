'use strict';
(() => {
 const handler=window.webkit?.messageHandlers?.taupe;
 if(!handler)return;
 const events=new Map();
 Object.defineProperty(window,'taupeEvent',{value:(name,data)=>events.get(name)?.(data)});
 Object.defineProperty(window,'taupe',{value:Object.freeze({
   call:async(name,...args)=>handler.postMessage([name,...args]),
   on:(name,cb)=>{events.set(name,cb);return ()=>events.delete(name);}
 })});
})();
