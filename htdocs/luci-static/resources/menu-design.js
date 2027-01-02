'use strict';'require baseclass';'require fs';'require request';'require ui';return baseclass.extend({__init__:function(){var params=new URLSearchParams(window.location.search);var forceFlush=(params.get('menu')==='flush');if(forceFlush){ui.menu.flushCache();try{window.sessionStorage.removeItem('design.menu.fw-target');window.sessionStorage.removeItem('design.menu.stamp-checked');}catch(e){}
params.delete('menu');window.history.replaceState(null,'',window.location.pathname+
(params.toString()?'?'+params.toString():'')+
window.location.hash);}
this.dynamicMenuTargets=this.loadCachedDynamicTargets();var startPromise=forceFlush?this.syncConditionalMenuCache(true):Promise.resolve();startPromise.then(L.bind(function(){return ui.menu.load().then(L.bind(this.render,this));},this)).then(L.bind(function(){this.refreshDynamicTargetsBackground();if(!forceFlush)
this.syncConditionalMenuCacheBackground();},this));},loadCachedDynamicTargets:function(){var targets={};if(!document.body.classList.contains('logged-in'))
return targets;try{var cached=window.sessionStorage.getItem('design.menu.fw-target');if(cached&&cached!=='nftables')
targets['admin/status/nftables']=cached;}catch(e){}
return targets;},refreshDynamicTargetsBackground:function(){if(!document.body.classList.contains('logged-in'))
return;try{if(window.sessionStorage.getItem('design.menu.fw-target')!=null)
return;}catch(e){}
if(L.hasSystemFeature('firewall4')){try{window.sessionStorage.setItem('design.menu.fw-target','nftables');}catch(e){}
return;}
this.resolveFirewallMenuTarget().then(L.bind(function(target){var val=target||'nftables';try{window.sessionStorage.setItem('design.menu.fw-target',val);}catch(e){}
if(target&&this.dynamicMenuTargets['admin/status/nftables']!==target){this.dynamicMenuTargets['admin/status/nftables']=target;var link=document.querySelector('#mainmenu a[href$="/admin/status/nftables"]');if(link)
link.setAttribute('href',L.url.apply(L,target.split('/')));}},this));},syncConditionalMenuCacheBackground:function(){if(!document.body.classList.contains('logged-in'))
return;var checkKey='design.menu.stamp-checked';var now=Date.now();try{var last=Number(window.sessionStorage.getItem(checkKey)||'0');if(last>0&&(now-last)<120000)
return;window.sessionStorage.setItem(checkKey,String(now));}catch(e){}
this.syncConditionalMenuCache(false).then(L.bind(function(changed){if(changed){ui.menu.load().then(L.bind(this.render,this));}},this));},resolveFirewallMenuTarget:function(){return L.resolveDefault(fs.exec_direct('/usr/sbin/nft',['--terse','--json','list','ruleset'],'json'),null).then(function(nft){var hasTables=false;if(!Array.isArray(nft&&nft.nftables))
return null;for(var i=0;i<nft.nftables.length;i++){if(nft.nftables[i]&&nft.nftables[i].hasOwnProperty('table')){hasTables=true;break;}}
return hasTables?null:'admin/status/nftables/iptables';});},getMenuHref:function(url,child){var path=[url,child.name].filter(Boolean).join('/'),target=this.dynamicMenuTargets[path];if(target)
return L.url.apply(L,target.split('/'));return L.url(url,child.name);},getFileListStamp:function(path,suffix){return L.resolveDefault(fs.list(path),[]).then(function(entries){return entries.filter(function(entry){return entry&&entry.type==='file'&&(suffix==null||entry.name.endsWith(suffix));}).map(function(entry){return[entry.name,entry.mtime||0,entry.size||0].join(':');}).sort().join('|');});},getConditionalMenuStamp:function(){return Promise.all([this.getFileListStamp('/usr/share/luci/menu.d','.json'),this.getFileListStamp('/usr/share/rpcd/acl.d','.json'),L.resolveDefault(fs.stat('/etc/config/wireless'),null),L.resolveDefault(fs.stat('/etc/config/google_fu_mode'),null)]).then(function(stamps){return JSON.stringify({menu_definitions:stamps[0],acl_definitions:stamps[1],wireless_config:stamps[2]?[stamps[2].mtime||0,stamps[2].size||0].join(':'):'absent',google_fu_mode:stamps[3]?[stamps[3].mtime||0,stamps[3].size||0].join(':'):'absent'});});},flushBackendMenuCache:function(){ui.menu.flushCache();return L.resolveDefault(request.get(L.url('admin/services/theme_menu_flush')),null).then(function(){ui.menu.flushCache();}).then(function(){ui.menu.flushCache();});},syncConditionalMenuCache:function(force){var storageKey='design.menu.condition-stamp';if(!document.body.classList.contains('logged-in'))
return Promise.resolve(false);return this.getConditionalMenuStamp().then(L.bind(function(stamp){var previousStamp=null;var storageAvailable=true;try{previousStamp=window.localStorage.getItem(storageKey);}catch(e){storageAvailable=false;}
if(!force){if(!storageAvailable)
return false;if(previousStamp===null){try{window.localStorage.setItem(storageKey,stamp);}catch(e){}
return false;}
if(previousStamp===stamp)
return false;}
return this.flushBackendMenuCache().then(function(){ui.menu.menu=null;if(storageAvailable){try{window.localStorage.setItem(storageKey,stamp);}catch(e){}}
return true;});},this));},render:function(tree){var node=tree,url='';this.renderModeMenu(node);var dispatchpath=L.env.dispatchpath||[];var tabRendered=false;if(dispatchpath.length>=3){for(var i=0;i<3&&node;i++){node=node.children?node.children[dispatchpath[i]]:null;url=url+(url?'/':'')+dispatchpath[i];}
if(node){this.renderTabMenu(node,url);tabRendered=true;}}
if(!tabRendered){var tabContainer=document.querySelector('#tabmenu');if(tabContainer){tabContainer.textContent='';tabContainer.style.display='none';}}
if(!this._boundEvents){this._boundEvents=true;var showSideBtn=document.querySelector('.showSide');var darkMask=document.querySelector('.darkMask');if(showSideBtn)
showSideBtn.addEventListener('click',ui.createHandlerFn(this,'handleSidebarToggle'));if(darkMask)
darkMask.addEventListener('click',ui.createHandlerFn(this,'handleSidebarToggle'));window.addEventListener('resize',this.handleSidebarToggle,true);}
var loadingEl=document.querySelector(".main > .loading");if(loadingEl){loadingEl.style.opacity='0';loadingEl.style.visibility='hidden';}
if(window.innerWidth<=992){var mainLeft=document.querySelector('.main-left');if(mainLeft)
mainLeft.style.width='0';}
var mainRight=document.querySelector('.main-right');if(mainRight)
mainRight.style.overflow='auto';},handleMenuExpand:function(ev){var a=ev.target,slide=a.parentNode,slide_menu=a.nextElementSibling;var collapse=false;document.querySelectorAll('.main .main-left .nav > li >ul.active').forEach(function(ul){if(typeof $!=='undefined'&&$.fn&&$.fn.slideUp){$(ul).stop(true).slideUp("fast",function(){ul.classList.remove('active');if(ul.previousElementSibling)
ul.previousElementSibling.classList.remove('active');});}else{ul.style.display='none';ul.classList.remove('active');if(ul.previousElementSibling)
ul.previousElementSibling.classList.remove('active');}
if(!collapse&&ul===slide_menu){collapse=true;}});if(!slide_menu)
return;if(!collapse){if(typeof $!=='undefined'&&$.fn&&$.fn.slideDown){$(slide).find(".slide-menu").slideDown("fast",function(){slide_menu.classList.add('active');a.classList.add('active');});}else{var slideMenus=slide.querySelectorAll('.slide-menu');slideMenus.forEach(function(menu){menu.style.display='block';});slide_menu.classList.add('active');a.classList.add('active');}
a.blur();}
ev.preventDefault();ev.stopPropagation();},/* 图标键：style.css 里所有 [data-title="..."] 规则用的都是英文名（Status / System /
   Services / Network / Logout …），而 child.title 在中文界面下已被 i18n 翻译成
   「系统 / 服务 / 网络」，直接拿它当 data-title 会导致除 Home、Status 外的图标全部
   失效。这里改为按与语言无关的 child.name（LuCI 节点名恒为英文 slug）映射，
   未收录的节点退回首字母大写的节点名，中英文界面都能命中图标。 */
iconKey:function(child){var alias={status:'Status',system:'System',services:'Services',network:'Network',docker:'Docker',nas:'NAS',vpn:'VPN',modem:'Modem',mobile:'Mobile',mobile_service:'Mobile_Service',cellular:'Cellular',wwan:'WWAN',modemmanager:'ModemManager',statistics:'Statistics',control:'Control',asterisk:'Asterisk',nlbwmon:'Bandwidth Monitor',setup:'Inital Setup',setup_wizard:'Setup_Wizard',store:'iStore',login:'Login',logout:'Logout',reboot:'Reboot'};var n=String((child&&child.name)||'').toLowerCase();if(alias[n])return alias[n];if(!n)return String((child&&child.title)||'').replace(/ /g,'_');return n.charAt(0).toUpperCase()+n.slice(1);},renderMainMenu:function(tree,url,level){
/* LuCI 25.12 sidebar: render the top-level categories of the active mode.
   The "Home" category (admin/home|dashboard|quickstart) becomes a single
   non-expandable house-icon link, while "Status" stays a normal expandable
   category. Previously Status was renamed to Home, which produced two Home
   entries and left the real Home category without an icon. */
var container=document.querySelector('#mainmenu');
if(!container)
return E([]);
container.textContent='';
var children=ui.menu.getChildren(tree);
if(children.length==0){container.style.display='none';return E([]);}
var dispatchpath=L.env.dispatchpath||[];
var isZh=(document.documentElement.lang||'').toLowerCase().indexOf('zh')===0;
var self=this;
var ul=E('ul',{'class':'nav'});
/* Pick exactly ONE "Home" node. The dashboard node (e.g. luci-app-maofan's
   admin/dashboard) is preferred: that is the real overview page, while
   admin/status/overview is the "Status" page and must not be reused here. */
var homeLike=children.filter(function(c){
return ['home','dashboard','quickstart','overview'].indexOf(c.name)>=0||
/^(home|主页|总览|overview|dashboard)$/i.test(c.title||'');});
var homeNode=null;
['dashboard','home','quickstart','overview'].some(function(n){
homeNode=homeLike.filter(function(c){return c.name==n;})[0]||null;return !!homeNode;});
if(!homeNode)
homeNode=homeLike[0]||null;
if(!homeNode){
var fbActive=(dispatchpath[1]=='status'&&(dispatchpath[2]=='overview'||!dispatchpath[2]));
ul.appendChild(E('li',{'class':'slide home-slide'+(fbActive?' active':'')},[
E('a',{'class':'menu home-link'+(fbActive?' active':''),'href':L.url('admin/status/overview'),'data-title':'Home'},[isZh?'主页':_('Home')])]));
}
children.forEach(function(child){
if(child!==homeNode&&homeLike.indexOf(child)>=0)
return;
var subs=ui.menu.getChildren(child);
var hasChildren=subs.length>0;
var rawTitle=child.title||'';
var isHome=(child===homeNode);
var isStatus=(child.name=='status'||/^(status|状态)$/i.test(rawTitle));
var active=(dispatchpath[1]==child.name);
/* data-title drives the iconfont glyphs in style.css */
var englishTitle=isHome?'Home':self.iconKey(child);
var label=isHome?(isZh?'主页':_('Home')):_(rawTitle);
/* Home points at its OWN node (or its first child), never at status/overview. */
var href=hasChildren?self.getMenuHref(url+'/'+child.name,subs[0]):self.getMenuHref(url,child);
var a=E('a',{'class':'menu'+(active?' active':'')+(isHome?' home-link':''),
'href':href,'data-title':englishTitle,
'click':(!isHome&&hasChildren)?ui.createHandlerFn(self,'handleMenuExpand'):null},[label]);
var li=E('li',{'class':'slide'+(active?' active':'')+(isHome?' home-slide':'')},[a]);
if(!isHome&&hasChildren){
var subul=E('ul',{'class':'slide-menu'+(active?' active':'')});
subs.forEach(function(sub){
var subActive=active&&dispatchpath[2]==sub.name;
subul.appendChild(E('li',{'class':subActive?'active':''},[
E('a',{'href':self.getMenuHref(url+'/'+child.name,sub)},[_(sub.title)])
]));
});
li.appendChild(subul);
}
ul.appendChild(li);
});
container.appendChild(ul);
container.style.display='';
return ul;
},renderModeMenu:function(tree){var ul=document.querySelector('#modemenu');if(!ul)return;ul.textContent='';var children=ui.menu.getChildren(tree);var renderedMain=false;var requestpath=L.env.requestpath||[];for(var i=0;i<children.length;i++){var isActive=(requestpath.length?children[i].name==requestpath[0]:i==0);ul.appendChild(E('li',{},[E('a',{'href':L.url(children[i].name),'class':isActive?'active':null},[_(children[i].title)])]));if(isActive){this.renderMainMenu(children[i],children[i].name);renderedMain=true;}
if(i>0&&i<children.length)
ul.appendChild(E('li',{'class':'divider'},[E('span')]))}
if(!renderedMain){var mainContainer=document.querySelector('#mainmenu');if(mainContainer){mainContainer.textContent='';mainContainer.style.display='none';}}
if(ul.parentElement)
ul.parentElement.style.display=(children.length>1)?'':'none';},renderTabMenu:function(tree,url,level){var container=document.querySelector('#tabmenu'),l=(level||0)+1,ul=E('ul',{'class':'tabs'}),children=ui.menu.getChildren(tree),activeNode=null;if(!container)
return E([]);if(l==1){container.textContent='';container.style.display='none';}
if(children.length==0)
return E([]);for(var i=0;i<children.length;i++){var isActive=(L.env.dispatchpath[l+2]==children[i].name),activeClass=isActive?' active':'',className='tabmenu-item-%s %s'.format(children[i].name,activeClass);ul.appendChild(E('li',{'class':className},[E('a',{'href':L.url(url,children[i].name)},[_(children[i].title)])]));if(isActive)
activeNode=children[i];}
container.appendChild(ul);container.style.display='';if(activeNode)
container.appendChild(this.renderTabMenu(activeNode,url+'/'+activeNode.name,l));return ul;},handleSidebarToggle:function(ev){var width=window.innerWidth,darkMask=document.querySelector('.darkMask'),mainRight=document.querySelector('.main-right'),mainLeft=document.querySelector('.main-left'),open=mainLeft.style.width=='';if(width>992||ev.type=='resize')
open=true;darkMask.style.visibility=open?'':'visible';darkMask.style.opacity=open?'':1;if(width<=992)
mainLeft.style.width=open?'0':'';else
mainLeft.style.width=''
mainLeft.style.transition='visibility 2000ms, width 200ms';mainLeft.style.visibility=open?'':'visible';mainRight.style['overflow-y']=open?'auto':'visible';var header=document.querySelector("header");if(header){if(typeof $!=='undefined'&&$.fn&&$.fn.css){$("header").css("box-shadow",open?"0 2px 4px rgb(0 0 0 / 8%)":"17rem 2px 4px rgb(0 0 0 / 8%)");}else{header.style.boxShadow=open?"0 2px 4px rgb(0 0 0 / 8%)":"17rem 2px 4px rgb(0 0 0 / 8%)";}}},});