(function(){
  function hash(s){var h=2166136261;for(var i=0;i<s.length;i++){h^=s.charCodeAt(i);h=Math.imul(h,16777619);}return h>>>0;}
  function getSeen(){try{return new Set(JSON.parse(localStorage.getItem('os_seen_v1')||'[]'));}catch(e){return new Set();}}
  function markSeen(a){try{var s=getSeen();a.forEach(function(x){s.add(x);});localStorage.setItem('os_seen_v1',JSON.stringify(Array.from(s).slice(-500)));}catch(e){}}
  function seed(){try{var now=Date.now();var last=+(localStorage.getItem('os_visit_v1')||0);var sd=+(localStorage.getItem('os_seed_v1')||0);if(!sd||now-last>1800000){sd=Math.floor(Math.random()*2147483647);localStorage.setItem('os_seed_v1',String(sd));}localStorage.setItem('os_visit_v1',String(now));return sd;}catch(e){return 1;}}
  var p=location.pathname;
  if(p==='/'||!/^(\/discover|\/search|\/categories|\/locations|\/top-businesses|\/near-me)/.test(p))return;
  function slugOf(el){var a=el.querySelector('a[href^="/"]');return a?a.getAttribute('href').slice(1):'';}
  function run(){
    var seen=getSeen();var sd=seed();
    var links=Array.prototype.slice.call(document.querySelectorAll('a[href^="/"]')).filter(function(a){return /^\/[a-z0-9][a-z0-9-]*$/.test(a.getAttribute('href'));});
    var roots=[];
    links.forEach(function(a){var el=a.closest('[class*="rounded"]')||a.parentElement;if(roots.indexOf(el)<0)roots.push(el);});
    var groups=[];
    roots.forEach(function(el){var par=el.parentElement;var g=null;for(var i=0;i<groups.length;i++){if(groups[i].par===par){g=groups[i];break;}}if(!g){g={par:par,arr:[]};groups.push(g);}g.arr.push(el);});
    groups.forEach(function(g){
      if(g.arr.length<2)return;
      var unseen=g.arr.filter(function(el){return !seen.has(slugOf(el));});
      var seenA=g.arr.filter(function(el){return seen.has(slugOf(el));});
      unseen.sort(function(a,b){return hash(slugOf(a)+':'+sd)-hash(slugOf(b)+':'+sd);});
      seenA.sort(function(a,b){return hash(slugOf(a)+':'+sd)-hash(slugOf(b)+':'+sd);});
      var order=unseen.concat(seenA);
      order.forEach(function(el){g.par.appendChild(el);});
      markSeen(order.map(slugOf));
    });
  }
  if(document.readyState==='loading'){document.addEventListener('DOMContentLoaded',function(){setTimeout(run,700);});}
  else{setTimeout(run,700);}
})();
