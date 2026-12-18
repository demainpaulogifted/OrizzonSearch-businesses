(function(){
  function hash(s){var h=2166136261;for(var i=0;i<s.length;i++){h^=s.charCodeAt(i);h=Math.imul(h,16777619);}return h>>>0;}
  function getSeen(){try{return new Set(JSON.parse(localStorage.getItem('os_seen_v1')||'[]'));}catch(e){return new Set();}}
  function markSeen(a){try{var s=getSeen();a.forEach(function(x){s.add(x);});localStorage.setItem('os_seen_v1',JSON.stringify(Array.from(s).slice(-500)));}catch(e){}}
  function seed(){try{var now=Date.now();var last=+(localStorage.getItem('os_visit_v1')||0);var sd=+(localStorage.getItem('os_seed_v1')||0);if(!sd||now-last>1800000){sd=Math.floor(Math.random()*2147483647);localStorage.setItem('os_seed_v1',String(sd));}localStorage.setItem('os_visit_v1',String(now));return sd;}catch(e){return 1;}}

  function rewriteCategoryLinks(){
    var as=document.querySelectorAll('a[href^="/categories#"],a[href^="/categories/#"],a[href^="#"]');
    for(var i=0;i<as.length;i++){
      var a=as[i],h=a.getAttribute('href')||'';
      var m=h.indexOf('#');
      if(m>-1){var s=h.slice(m+1);if(/^[a-z0-9][a-z0-9-]*$/.test(s))a.setAttribute('href','/categories/'+s);}
    }
  }

  function slugOf(a){var h=a.getAttribute('href')||'';var i=h.indexOf('?');var p=i>-1?h.slice(0,i):h;var parts=p.split('/');return parts[parts.length-1]||'';}

  function ancestorFor(a){
    var el=a.closest('[class*="rounded"],[class*="card"],[class*="chip"],[class*="category"],li,article');
    if(el)return el;
    var p=a.parentElement;return p?p.parentElement||p:a.parentElement;
  }

  function shuffleCategories(){
    var sd=seed();
    var as=Array.prototype.slice.call(document.querySelectorAll('a[href^="/categories/"]'));
    var groups={};
    as.forEach(function(a){
      var anc=ancestorFor(a);
      var par=anc&&anc.parentElement?anc.parentElement:anc;
      if(!par)return;
      var key=(par.getAttribute('data-ck')||null);
      if(!key){key='ck-'+Math.random().toString(36).slice(2);par.setAttribute('data-ck',key);}
      if(!groups[key])groups[key]={par:par,items:[]};
      var anc2=a.closest('[class*="rounded"],[class*="card"],[class*="chip"],[class*="category"],li,article')||a.parentElement;
      groups[key].items.push(anc2);
    });
    for(var k in groups){
      var g=groups[k];
      if(g.items.length<2)continue;
      var unique=[];var seen={};
      g.items.forEach(function(it){if(!seen[it]){seen[it]=1;unique.push(it);}});
      unique.sort(function(x,y){
        var a1=x.querySelector('a[href^="/categories/"]')||x.querySelector('a[href^="#"]');
        var a2=y.querySelector('a[href^="/categories/"]')||y.querySelector('a[href^="#"]');
        var s1=a1?slugOf(a1):'';
        var s2=a2?slugOf(a2):'';
        return hash(s1+':'+sd)-hash(s2+':'+sd);
      });
      unique.forEach(function(el){g.par.appendChild(el);});
    }
  }

  function bizSlug(el){var a=el.querySelector('a[href^="/"]');if(!a)return '';var h=a.getAttribute('href');return /^\/[a-z0-9][a-z0-9-]*$/.test(h)?h.slice(1):'';}
  function shuffleBusiness(){
    var p=location.pathname;
    if(p==='/'||!/^(\/discover|\/search|\/categories|\/locations|\/top-businesses|\/near-me)/.test(p))return;
    var seen=getSeen();var sd=seed();
    var links=Array.prototype.slice.call(document.querySelectorAll('a[href^="/"]')).filter(function(a){return /^\/[a-z0-9][a-z0-9-]*$/.test(a.getAttribute('href'));});
    var roots=[];links.forEach(function(a){var el=a.closest('[class*="rounded"]')||a.parentElement;if(el&&roots.indexOf(el)<0)roots.push(el);});
    var groups={};
    roots.forEach(function(el){
      var par=el.parentElement;var key=(par.getAttribute('data-bk')||null);
      if(!key){key='bk-'+Math.random().toString(36).slice(2);par.setAttribute('data-bk',key);}
      if(!groups[key])groups[key]={par:par,items:[]};
      groups[key].items.push(el);
    });
    for(var k in groups){
      var g=groups[k];
      if(g.items.length<2)continue;
      var unique=[];var seenEl={};
      g.items.forEach(function(it){if(!seenEl[it]){seenEl[it]=1;unique.push(it);}});
      var unseen=unique.filter(function(el){var s=bizSlug(el);return s&&!seen.has(s);});
      var seenA=unique.filter(function(el){var s=bizSlug(el);return s&&seen.has(s);});
      unseen.sort(function(a,b){return hash(bizSlug(a)+':'+sd)-hash(bizSlug(b)+':'+sd);});
      seenA.sort(function(a,b){return hash(bizSlug(a)+':'+sd)-hash(bizSlug(b)+':'+sd);});
      var order=unseen.concat(seenA);
      order.forEach(function(el){g.par.appendChild(el);});
      markSeen(order.map(bizSlug).filter(Boolean));
    }
  }

  function run(){
    rewriteCategoryLinks();
    shuffleCategories();
    shuffleBusiness();
  }
  if(document.readyState==='loading'){document.addEventListener('DOMContentLoaded',function(){setTimeout(run,700);});}
  else{setTimeout(run,700);}
})();
