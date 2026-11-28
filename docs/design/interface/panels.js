/* The design model contains only fictional items. It never reads the host filesystem. */
(() => {
  const views = window.FMViews ||= {};
  const root = '/Users/studio';
  const home = root + '/Documents';
  const project = home + '/海岸手册';
  const dir = (name) => ({ name, kind: 'folder' });
  const file = (name, size, text = '') => ({ name, size, text, kind: 'file' });
  const folders = {
    '/': [dir('Users')], '/Users': [dir('studio')],
    [root]: [dir('Documents'), dir('Desktop'), dir('Downloads'), dir('Pictures')],
    [home]: [dir('海岸手册'), dir('参考资料')],
    [home + '/参考资料']: [file('字体选择.md', '2 KB', '# 字体选择\n\n正文使用系统字体。')],
    [project]: [
      dir('交付文件'), dir('参考素材'), dir('设计稿'),
      file('北岸勘景.jpg', '805 KB'),
      file('现场记录.md', '4 KB', '# 现场记录\n\n北岸步道，清晨。\n\n光落在潮汐留下的纹理上。\n第二版封面将保留这段海岸线。'),
      file('色彩清单.csv', '2 KB', '名称,颜色\n海松绿,#567568\n沙白,#E7E5D8'),
      file('项目简报.pdf', '1.2 MB', '海岸手册\n\n项目简报\n\n采集海岸线的材质、色彩与现场声音。'),
      file('阅读须知.txt', '1 KB', '交付前请核对图片、文件名与导出尺寸。')
    ],
    [project + '/交付文件']: [file('交付说明.txt', '1 KB', '印刷文件已归档。')],
    [project + '/参考素材']: [file('颜色参考.csv', '2 KB', '海松绿,#567568')],
    [project + '/设计稿']: [file('布局草案.md', '3 KB', '# 布局草案\n\n封面 / 目录 / 正文')],
    [root + '/Desktop']: [file('收件清单.txt', '1 KB', '今天需要归档的资料。')],
    [root + '/Downloads']: [file('文件清单.csv', '1 KB', '名称,版本\n海岸手册,01')],
    [root + '/Pictures']: [file('北岸勘景.jpg', '805 KB')]
  };
  const places = [
    ['下载', root + '/Downloads', 'download'], ['文稿', home, 'file'], ['桌面', root + '/Desktop', 'monitor'],
    ['应用程序', '/Applications', 'grid'], ['主文件夹', root, 'home'], ['图片', root + '/Pictures', 'image'],
    ['音乐', root + '/Music', 'music'], ['影片', root + '/Movies', 'film'], ['公共', root + '/Public', 'folder'],
    ['实用工具', '/Applications/Utilities', 'settings'], ['资源库', root + '/Library', 'folder'], ['宗卷', '/Volumes', 'folder']
  ];
  const drawer = { path: project, selected: '现场记录.md', history: [project], cursor: 0, query: '', layout: 'list', places: true, pinned: false, sort: 'name', preview: false, auto: false };
  let finderMode = 'context';
  let finderTarget = project;
  let finderSelection = '现场记录.md';
  let pendingDraft = null;
  let sampleClipboard = '海岸观察，记录于周六清晨。';
  const search = { scope: 0, query: '', selected: 0 };
  const e = (s) => FM.esc(String(s ?? ''));
  const i = (n,s=16) => FM.icon(n,s);
  const doc = (name, size=30) => FM.doc(name.split('.').pop(), size);
  const glyph = (item, size=30) => item.kind === 'folder' ? '<span class="fp-folder" style="--folder-size:'+size+'px" aria-hidden="true"></span>' : doc(item.name, size);
  const button = (id, icon, label, selected=false) => '<button type="button" class="fp-icon'+(selected?' fp-on':'')+'" data-act="'+id+'" aria-label="'+e(label)+'" title="'+e(label)+'">'+i(icon)+'</button>';
  const kb = (s) => '<kbd>'+e(s)+'</kbd>';
  const onceFocused = (node) => requestAnimationFrame(()=>{if(node?.isConnected)node.focus({preventScroll:true})});
  const base = path => path.split('/').filter(Boolean).at(-1) || '/';
  const join = (p,n) => (p==='/'?'':p)+'/'+n;
  const match = (value,q) => q.trim().toLocaleLowerCase().split(/\s+/).every(t=>value.toLocaleLowerCase().includes(t));
  const dialogFoot = (title, action='ok') => '<div class="fp-dialog-foot"><button type="button" data-act="cancel">取消</button><button class="fp-primary" data-act="'+action+'">'+e(title)+'</button></div>';
  function closeScene(host, title, icon, open) {
    host.innerHTML='<div class="fp-stage fp-closed"><button type="button" class="fp-reopen">'+i(icon,20)+'<span>'+e(title)+'</span></button></div>';
    host.querySelector('button').onclick=open;
    onceFocused(host.querySelector('button'));
  }
  function listed() {
    const entries=(folders[drawer.path] || []).filter(item=>match(item.name,drawer.query));
    const bytes = str => parseFloat(str || '0') * (str?.includes('MB') ? 1024 : 1);
    return entries.sort((a,b)=>Number(b.kind==='folder')-Number(a.kind==='folder') || (drawer.sort==='size' ? bytes(b.size)-bytes(a.size) : 0) || a.name.localeCompare(b.name,'zh-CN',{numeric:true}));
  }
  function childOf(path, name) { return (folders[path] || []).find(x=>x.name===name); }
  function navigate(path, select='', push=true) {
    drawer.query=''; drawer.selected=select; drawer.preview=false;
    if(push && path !== drawer.path) {
      drawer.history=drawer.history.slice(0,drawer.cursor+1);drawer.history.push(path);drawer.cursor++;
    }
    drawer.path=path;
  }
  function openDraft(options={}) { pendingDraft=options; FM.go('create'); }
  views.openDraft=openDraft;
  function menu(panel, anchor, rows, handler) {
    panel.querySelector('.fp-popover')?.remove();
    const pop=document.createElement('div');pop.className='fp-popover';pop.setAttribute('role','group');
    pop.setAttribute('aria-label',anchor.getAttribute('aria-label')||anchor.textContent);
    pop.innerHTML=rows.map(([id,label,mark])=>'<button type="button" data-choice="'+e(id)+'"><span>'+e(label)+'</span>'+e(mark||'')+'</button>').join('');
    panel.append(pop);
    const a=anchor.getBoundingClientRect(), box=panel.getBoundingClientRect(), pw=pop.offsetWidth;
    pop.style.left=Math.max(5,Math.min(box.width-pw-6,a.left-box.left))+'px';
    pop.style.top=Math.max(4,Math.min(box.height-pop.offsetHeight-8,a.bottom-box.top+4))+'px';
    const dismiss=()=>{pop.remove(); if(anchor.isConnected)anchor.focus({preventScroll:true})};
    pop.onclick=ev=>{const opt=ev.target.closest('[data-choice]');if(opt){dismiss();handler(opt.dataset.choice)}};
    pop.onkeydown=ev=>{
      const choices=[...pop.querySelectorAll('button')],idx=choices.indexOf(document.activeElement);
      if(ev.key==='Escape'){ev.preventDefault();ev.stopPropagation();dismiss()}
      if(['ArrowDown','ArrowUp'].includes(ev.key)){ev.preventDefault();ev.stopPropagation();choices[(idx+(ev.key==='ArrowDown'?1:-1)+choices.length)%choices.length].focus()}
    };
    pop.addEventListener('focusout',()=>queueMicrotask(()=>{if(pop.isConnected&&!pop.contains(document.activeElement))pop.remove()}));
    onceFocused(pop.querySelector('button'));
  }
  function previewContent(item) {
    if(!item) return '';
    if(item.name==='北岸勘景.jpg')return '<img class="fp-real-preview" src="images/coast.jpg" alt="薄雾中的沿海山脊">';
    if(item.name.endsWith('.png'))return '<div class="fp-image-preview" role="img" aria-label="封面色彩构图示例"><b></b><b></b><b></b><b></b></div>';
    return '<pre class="fp-preview-text">'+e(item.text || item.name)+'</pre>';
  }
  function drawerView(host) {
    let renaming=false;
    let palette=null;

    const close=()=>closeScene(host,'打开文件抽屉','sidebar',()=>drawerView(host));
    const pick = path=>{
      if(Object.hasOwn(folders,path)) {navigate(path);render();return}
      FM.dialog('授权文件夹', '<p>需要选择示例文件夹「'+e(base(path))+'」，才能查看其中的项目。</p>'+dialogFoot('选择此文件夹'), dlg=>{
        dlg.querySelector('[data-act="cancel"]').onclick=FM.closeDialog;
        dlg.querySelector('[data-act="ok"]').onclick=()=>{FM.closeDialog();folders[path]=[];navigate(path);render()};
      });
    };
    const selection=()=>childOf(drawer.path,drawer.selected);
    const focusList=()=>onceFocused(host.querySelector('.fp-files'));
    function showList(rebuild=true) {
      const list=host.querySelector('.fp-files');
      const entries=listed();
      if(rebuild)list.innerHTML=entries.length ? entries.map(item=>'<button type="button" class="fp-entry" role="option" tabindex="-1" aria-selected="'+(drawer.selected===item.name)+'" data-file="'+e(item.name)+'">'+glyph(item,drawer.layout==='grid'?44:27)+'<span class="fp-filename">'+e(item.name)+'</span><small>'+e(item.size || '文件夹')+'</small></button>').join('') : '<div class="fp-empty">'+i(drawer.query?'search':'folder',24)+'<span>'+e(drawer.query?'没有匹配的项目':'文件夹为空')+'</span></div>';
      if(!rebuild)for(const row of list.querySelectorAll('[data-file]'))row.setAttribute('aria-selected',String(row.dataset.file===drawer.selected));
      const selected=selection(), act=host.querySelector('[data-act="actions"]');
      act.disabled=!selected;
      host.querySelector('.fp-count').textContent=selected?'已选 1 项':entries.length+' 项';
      const pv=host.querySelector('.fp-inline-preview'),preview=!!selected&&selected.kind==='file'&&(drawer.preview||drawer.auto);
      pv.hidden=!preview;
      pv.innerHTML=preview?'<header><b>'+e(selected.name)+'</b>'+button('endpreview','x','关闭预览')+'</header>'+previewContent(selected):'';
    }
    function setSelection(name){drawer.selected=name;drawer.preview=false;showList(false)}
    function newFolder(){
      FM.dialog('新建文件夹','<label class="fp-form-label">文件夹名称<input class="fp-field" value="未命名文件夹" autocomplete="off"></label><p class="fp-error" aria-live="polite"></p>'+dialogFoot('新建'),dlg=>{
        const field=dlg.querySelector('input'),err=dlg.querySelector('.fp-error');
        field.select();dlg.querySelector('[data-act="cancel"]').onclick=FM.closeDialog;
        const save=()=>{const value=field.value.trim();if(!value||/[\\/:]/.test(value)||value==='.'||value==='..'||childOf(drawer.path,value)){err.textContent='请输入有效且未使用的名称。';return}folders[drawer.path].push(dir(value));folders[join(drawer.path,value)]=[];drawer.selected=value;FM.closeDialog();render()};
        dlg.querySelector('[data-act="ok"]').onclick=save;field.onkeydown=ev=>{if(ev.key==='Enter'&&!ev.isComposing){ev.preventDefault();save()}};
      });
    }
    function editName() {
      const item=selection(), entry=[...host.querySelectorAll('[data-file]')].find(x=>x.dataset.file===item?.name);
      if(!entry || !item || renaming)return;
      renaming=true;
      const input=document.createElement('input');input.className='fp-rename';input.value=item.name;input.setAttribute('aria-label','新的名称');
      entry.querySelector('.fp-filename').replaceWith(input);input.focus();input.setSelectionRange(0,item.kind==='file'&&item.name.lastIndexOf('.')>0?item.name.lastIndexOf('.'):item.name.length);
      const old=item.name;
      input.onblur=()=>{if(renaming){renaming=false;showList()}};
      input.onkeydown=ev=>{
        ev.stopPropagation();if(ev.isComposing)return;
        if(ev.key==='Escape'){renaming=false;showList();focusList()}
        if(ev.key!=='Enter')return;
        ev.preventDefault();const n=input.value.trim();
        if(!n||/[\\/:]/.test(n)||['.','..'].includes(n)||(n!==old&&childOf(drawer.path,n))){input.setCustomValidity('名称无效或已存在');input.reportValidity();return}
        if(item.kind==='folder'&&n!==old){const before=join(drawer.path,old),after=join(drawer.path,n);for(const path of Object.keys(folders).filter(p=>p===before||p.startsWith(before+'/'))){folders[after+path.slice(before.length)]=folders[path];delete folders[path]}}
        item.name=n;renaming=false;drawer.selected=n;showList();focusList();
      };
      input.oninput=()=>input.setCustomValidity('');
    }
    function actions() {
      const item=selection();if(!item)return;
      if(palette){palette.remove();palette=null;focusList();return}
      const area=host.querySelector('.fp-drawer');palette=document.createElement('section');palette.className='fp-palette';
      palette.innerHTML='<header>'+glyph(item,24)+'<b>'+e(item.name)+'</b>'+button('palclose','x','关闭操作')+'</header><label class="fp-filter">'+i('search',14)+'<input aria-label="搜索操作" placeholder="搜索操作…"></label><div class="fp-action-list"></div>';
      area.append(palette);
      const input=palette.querySelector('input'), rows=palette.querySelector('.fp-action-list');
      const options=[item.kind==='folder'?['open','进入文件夹','chevron-right','→']:['preview','快速查看','eye','Space'],['rename','重命名','edit','↩'],['reveal','在 Finder 中显示','search',''],['copy','复制路径','copy','']];
      let idx=0;
      const found=()=>options.filter(o=>match(o[1],input.value));
      const draw=()=>{rows.innerHTML=found().map(([command,title,ic,key],index)=>'<button data-command="'+command+'" class="'+(idx===index?'fp-selected':'')+'">'+i(ic)+e(title)+'<span>'+e(key)+'</span></button>').join('') || '<div class="fp-empty">没有匹配的操作</div>'};
      const end=(restoreFocus=true)=>{palette?.remove();palette=null;if(restoreFocus)focusList()};
      function run(cmd){
        end(cmd==='preview');if(cmd==='open'){navigate(join(drawer.path,item.name));render()}
        if(cmd==='preview'){drawer.preview=true;showList()}
        if(cmd==='rename')editName();
        if(cmd==='reveal'){finderTarget=drawer.path;finderSelection=item.name;finderMode='window';FM.go('finder')}
        if(cmd==='copy'){sampleClipboard=join(drawer.path,item.name);FM.toast('路径已复制到示例剪贴板');focusList()}
      }
      input.oninput=()=>{idx=0;draw()};rows.onclick=ev=>{const b=ev.target.closest('[data-command]');if(b)run(b.dataset.command)};
      palette.querySelector('[data-act="palclose"]').onclick=end;
      palette.onkeydown=ev=>{if(ev.isComposing)return;if(ev.key==='Escape'||(ev.metaKey&&ev.key.toLowerCase()==='k')){ev.preventDefault();ev.stopPropagation();end()}
        if(['ArrowUp','ArrowDown'].includes(ev.key)&&found().length){ev.preventDefault();ev.stopPropagation();idx=(idx+(ev.key==='ArrowUp'?-1:1)+found().length)%found().length;draw()}
        if(ev.key==='Enter'&&ev.target===input&&found()[idx]){ev.preventDefault();ev.stopPropagation();run(found()[idx][0])}};
      draw();onceFocused(input);
    }
    function render() {
      palette=null;renaming=false;
      const crumbs=['/',...drawer.path.split('/').filter(Boolean)];
      const preferences=views.drawerSettings?.()||{};
      const anchors={'左上':'nw','顶部':'n','右上':'ne','左侧':'w','右侧':'e','左下':'sw','底部':'s','右下':'se'};
      const anchor=anchors[preferences.position]||'e';
      const savedPlaces=savedFavorites().filter(x=>x.kind==='folder');
      const savedRows=savedPlaces.map(x=>'<button data-path="'+e(x.path)+'" class="'+(drawer.path===x.path?'fp-current':'')+'">'+i('folder',15)+'<span>'+e(x.title)+'</span></button>').join('');
      const placeButtons=places.map(([name,path,icon],index)=>'<button data-path="'+e(path)+'" title="'+e(name)+'" class="'+(path===drawer.path?'fp-current':'')+'">'+i(icon,15)+'<span>'+e(name)+'</span>'+(index<9?'<small>⌘'+(index+1)+'</small>':'')+'</button>').join('');
      host.innerHTML='<div class="fp-stage fp-edge" data-anchor="'+anchor+'" data-hints="'+String(preferences.hints!==false)+'"><section class="fp-drawer fp-window" aria-label="文件抽屉"><header class="fp-drawer-head"><span class="fp-brand-symbol">'+i('sidebar',20)+'</span><strong>文件抽屉</strong><div class="fp-spacer"></div><button class="fp-new" data-act="new">'+i('plus',14)+'新建'+i('chevron-down',11)+'</button>'+button('pin','pin',drawer.pinned?'取消固定':'固定文件抽屉',drawer.pinned)+button('close','x','收起抽屉')+'</header><div class="fp-nav">'+button('sidebar','sidebar',drawer.places?'收起位置':'展开位置',drawer.places)+button('back','chevron-left','后退')+button('forward','chevron-right','前进')+'<span class="fp-nav-rule"></span><nav class="fp-path" aria-label="当前位置">'+crumbs.map((n,idx)=>'<button data-path="'+e(idx===0?'/':'/'+crumbs.slice(1,idx+1).join('/'))+'">'+e(n)+'</button>').join('<span>›</span>')+'</nav>'+button('refresh','refresh','刷新')+'</div><div class="fp-columns '+(drawer.places?'':'fp-collapsed')+'"><aside class="fp-places"><div class="fp-mini-label">常用位置</div>'+placeButtons+(savedRows?'<div class="fp-mini-label fp-saved-label">已存文件夹</div>'+savedRows:'')+'</aside><div class="fp-browser"><header class="fp-browser-title">'+glyph(dir(''),37)+'<div><h2>'+e(base(drawer.path))+'</h2><small>'+e((folders[drawer.path]||[]).length)+' 个项目</small></div></header><div class="fp-list-tools"><label class="fp-filter">'+i('search',15)+'<input aria-label="搜索当前文件夹" placeholder="搜索当前文件夹" value="'+e(drawer.query)+'">'+kb('⌘F')+'</label>'+button('sort','sort','排序方式')+button('layout',drawer.layout==='grid'?'grid':'list','显示方式')+'</div><div class="fp-files '+e(drawer.layout)+'" tabindex="0" role="listbox" aria-label="文件列表"></div><div class="fp-inline-preview" hidden></div></div></div><footer class="fp-drawer-foot"><span class="fp-count"></span><div class="fp-spacer"></div><label class="fp-auto"><input type="checkbox" '+(drawer.auto?'checked':'')+'> 自动预览</label><span class="fp-nav-rule"></span><button data-act="actions" class="fp-act">'+i('list',14)+'操作 '+kb('⌘K')+'</button></footer></section></div>';
      const panel=host.querySelector('.fp-drawer'),filter=panel.querySelector('.fp-filter input');
      panel.querySelector('[data-act="back"]').disabled=drawer.cursor===0;panel.querySelector('[data-act="forward"]').disabled=drawer.cursor===drawer.history.length-1;
      filter.oninput=()=>{drawer.query=filter.value;drawer.preview=false;if(!listed().some(x=>x.name===drawer.selected))drawer.selected='';showList()};
      panel.querySelector('.fp-auto input').onchange=ev=>{drawer.auto=ev.target.checked;drawer.preview=false;showList()};
      panel.onclick=ev=>{
        const b=ev.target.closest('button');
        if(palette&&!palette.contains(ev.target)&&b?.dataset.act!=='actions'){palette.remove();palette=null}
        if(!b)return;
        if(b.dataset.file){if(!renaming){setSelection(b.dataset.file);focusList()}return}
        if(b.dataset.path){pick(b.dataset.path);return}
        switch(b.dataset.act){
          case 'back':case 'forward':drawer.cursor+=b.dataset.act==='back'?-1:1;navigate(drawer.history[drawer.cursor],'',false);render();break;
          case 'new':menu(panel,b,[['file','新建文件…','⌘N'],['folder','新建文件夹…','⇧⌘N']],x=>x==='folder'?newFolder():openDraft({source:'drawer',path:drawer.path}));break;
          case 'pin':drawer.pinned=!drawer.pinned;render();break;
          case 'sort':menu(panel,b,[['name','名称',drawer.sort==='name'?'✓':''],['size','大小',drawer.sort==='size'?'✓':'']],x=>{drawer.sort=x;showList()});break;
          case 'layout':menu(panel,b,[['grid','图标',''],['list','列表',''],['compact','紧凑列表','']].map(([v,l])=>[v,l,v===drawer.layout?'✓':'']),x=>{drawer.layout=x;render()});break;
          case 'sidebar':drawer.places=!drawer.places;render();break;
          case 'refresh':render();break;
          case 'actions':actions();break;
          case 'endpreview':drawer.preview=false;if(drawer.auto)drawer.auto=false;render();break;
          case 'close':close();break;
        }
      };
      const list=panel.querySelector('.fp-files');
      list.ondblclick=ev=>{const b=ev.target.closest('[data-file]');if(!b)return;const item=childOf(drawer.path,b.dataset.file);if(item?.kind==='folder'){navigate(join(drawer.path,item.name));render()}else{drawer.preview=true;showList()}};
      list.oncontextmenu=ev=>{const b=ev.target.closest('[data-file]');if(b){ev.preventDefault();setSelection(b.dataset.file);actions()}};
      panel.onkeydown=ev=>{
        if(ev.defaultPrevented||ev.isComposing||palette||renaming||ev.target.closest('.fp-popover'))return;
        const cmd=ev.metaKey||ev.ctrlKey,k=ev.key.toLowerCase(),input=ev.target===filter;
        if(cmd&&ev.altKey&&['1','2','3'].includes(k)){ev.preventDefault();drawer.layout=['grid','list','compact'][Number(k)-1];render();return}
        if(cmd&&!ev.altKey&&!ev.shiftKey&&/^[1-9]$/.test(k)){ev.preventDefault();pick(places[Number(k)-1][1]);return}
        if(cmd&&ev.shiftKey&&k==='p'){ev.preventDefault();drawer.pinned=!drawer.pinned;render();return}
        if(cmd&&['f','k','l','n','w'].includes(k)){ev.preventDefault();if(k==='f')filter.focus();if(k==='k')actions();if(k==='l'){drawer.places=!drawer.places;render()}if(k==='n')ev.shiftKey?newFolder():openDraft({source:'drawer',path:drawer.path});if(k==='w')close();return}
        if(ev.key==='Escape'){ev.preventDefault();if(input){focusList();return}if(drawer.preview){drawer.preview=false;showList()}else close();return}
        if(input&&ev.key==='Enter'){ev.preventDefault();if(listed()[0])setSelection(listed()[0].name);focusList();return}
        if(input||ev.target!==list||cmd||ev.altKey||ev.shiftKey)return;
        const entries=listed(),idx=entries.findIndex(x=>x.name===drawer.selected);
        if(['ArrowDown','ArrowUp'].includes(ev.key)&&entries.length){ev.preventDefault();const next=idx<0?(ev.key==='ArrowUp'?entries.length-1:0):(idx+(ev.key==='ArrowDown'?1:-1)+entries.length)%entries.length;setSelection(entries[next].name);list.querySelector('[aria-selected="true"]')?.scrollIntoView({block:'nearest'})}
        if(ev.key==='ArrowRight'&&selection()?.kind==='folder'){ev.preventDefault();navigate(join(drawer.path,drawer.selected));render()}
        if(ev.key==='ArrowLeft'&&drawer.path!=='/'){ev.preventDefault();const previous=base(drawer.path);navigate(drawer.path.slice(0,drawer.path.lastIndexOf('/'))||'/',previous);render()}
        if(ev.key===' '&&selection()?.kind==='file'){ev.preventDefault();drawer.preview=!drawer.preview;showList()}
        if(ev.key==='Enter'&&selection()){ev.preventDefault();editName()}
      };
      showList();focusList();
    }
    render();
  }
  views.drawer=drawerView;
  const activeTemplates=()=>views.enabledTemplates?.()||[];
  const isOffice=t=>!!t && ['docx','xlsx','pptx'].includes(t.ext);
  function templateText(template, name, timestamp) {
    const iso=timestamp.toISOString().replace(/\.\d{3}Z$/,'Z');
    const fields={fileName:name, date:iso.slice(0,10), isoDate:iso, year:iso.slice(0,4)};
    return (template?.body||'').replace(/\{\{(fileName|date|isoDate|year)\}\}/g,(_,key)=>fields[key]);
  }
  const draftPathLabel = p => p===root?'主文件夹':p===home?'文稿':base(p);
  function createView(host) {
    const opt=pendingDraft||{};pendingDraft=null;
    const image=opt.mode==='image', clipboard=opt.mode==='clipboard';
    const options=activeTemplates(),clock=new Date();
    const template=image?null:options.find(t=>t.id===opt.templateId)||options.find(t=>t.id===(opt.ext||'txt'));
    const format=image?'png':template?.ext||opt.ext||'txt';
    const d={path:opt.path||home, name:image?'剪贴板图像.png':template?.filename||'未命名.'+format,
      ext:format, template, edited:clipboard, renamed:false, value:clipboard?sampleClipboard:''};
    if(!clipboard)d.value=templateText(template,d.name,clock);
    function finish(saved) {
      if(opt.source==='drawer'){
        if(saved && drawer.path===d.path)drawer.selected=d.name;
        FM.go('drawer');
      }else if(opt.source==='settings'||opt.source==='finder')FM.go(opt.source);
      else closeScene(host,'打开新建文件','plus',()=>createView(host));
      if(saved)FM.toast('已在示例文件夹中创建 '+d.name);
    }
    host.innerHTML='<div class="fp-stage fp-center"><form class="fp-window fp-draft" aria-label="新建文件" novalidate><header class="fp-mini-toolbar">'+FM.traffic()+'<span>新建文件</span></header><div class="fp-form-scroll"><div class="fp-draft-identity"><div class="fp-draft-doc"></div><div><h2>新建文件</h2><span class="fp-draft-template"></span></div></div><div class="fp-form-first"><label class="fp-form-label">文件名<input name="name" class="fp-field" required autocomplete="off" spellcheck="false"></label><label class="fp-form-label">格式<input name="ext" aria-label="文件格式" list="fp-format-options" class="fp-field fp-suffix" autocomplete="off" spellcheck="false"><datalist id="fp-format-options">'+[...new Set(options.map(t=>t.ext))].map(x=>'<option value="'+e(x)+'"></option>').join('')+'</datalist></label></div><label class="fp-form-label fp-destination">保存位置<span class="fp-dest-field">'+i('folder',17)+'<select name="path" aria-label="保存位置"></select></span></label><div class="fp-content"></div><p class="fp-error" role="status"></p></div><footer class="fp-form-foot"><span>'+kb('⌘')+kb('↩')+' 创建</span><button type="button" data-cancel>取消</button><button type="submit" class="fp-primary">创建</button></footer></form></div>';
    const form=host.querySelector('form'),name=form.elements.namedItem('name'),ext=form.elements.namedItem('ext'),paths=form.elements.namedItem('path'),err=form.querySelector('.fp-error');
    const pathOptions=[...new Set([d.path,home,project,root+'/Desktop',root+'/Downloads'])];
    paths.innerHTML=pathOptions.map(p=>'<option value="'+e(p)+'">'+e(draftPathLabel(p))+'</option>').join('');
    function contentArea() {
      const area=form.querySelector('.fp-content');
      if(image) {area.innerHTML='<div class="fp-editor-title">图像预览</div>'+previewContent({name:'图片.png'});return}
      if(isOffice(d.template)) {area.innerHTML='<div class="fp-editor-title">文档模板</div><div class="fp-office">'+FM.doc(d.ext,36)+'<div><b>'+e(d.template.name)+'</b><small>创建时复制此模板的文档内容</small></div></div>';return}
      area.innerHTML='<div class="fp-editor-title"><label for="fp-draft-content">初始内容</label><button type="button" data-paste>粘贴示例文本</button></div><textarea id="fp-draft-content" name="content" rows="5" spellcheck="false" placeholder="在此输入文件内容…"></textarea>';
      const content=area.querySelector('textarea');content.value=d.value;
      content.oninput=()=>{d.value=content.value;d.edited=true};
      area.querySelector('[data-paste]').onclick=()=>{content.setRangeText(sampleClipboard,content.selectionStart,content.selectionEnd,'end');content.oninput();content.focus()};
    }
    function updateIdentity(){
      form.querySelector('.fp-draft-doc').innerHTML=FM.doc(d.ext||'txt',46);
      const title=form.querySelector('.fp-draft-template');
      if(image){title.textContent='剪贴板图像';return}
      title.innerHTML='<select aria-label="当前模板"><option value="">自定义文本格式</option>'+options.map(t=>'<option value="'+e(t.id)+'">'+e(t.name)+' · .'+e(t.ext)+'</option>').join('')+'</select>';
      const picker=title.querySelector('select');picker.value=d.template?.id||'';
      picker.onchange=()=>{
        const t=options.find(item=>item.id===picker.value)||null;
        if(isOffice(t)&&d.edited&&d.value){err.textContent='先创建或取消当前文本草稿，再使用文档模板。';picker.value=d.template?.id||'';return}
        changeFormat(t?.ext||d.ext,t);
      };
    }
    function changeFormat(value,t) {
      const suffix=value.replace(/^\.+/,'').trim().toLowerCase();
      const candidate=t===undefined?options.find(item=>item.id===suffix)||options.find(item=>item.ext===suffix):t;
      if(isOffice(candidate)&&d.edited&&d.value){ext.value=d.ext;err.textContent='先创建或取消当前文本草稿，再使用文档模板。';return}
      const prev=d.ext,stem=prev&&d.name.endsWith('.'+prev)?d.name.slice(0,-prev.length-1):d.name;
      d.ext=suffix;d.template=candidate||null;ext.value=suffix;
      if(!suffix)return;
      d.name=(!d.renamed&&candidate?.filename)||((stem||'未命名')+'.'+suffix);name.value=d.name;
      if(!d.edited)d.value=templateText(d.template,d.name,clock);
      updateIdentity();contentArea();err.textContent='';
    }
    updateIdentity();contentArea();name.value=d.name;ext.value=d.ext;ext.disabled=image;paths.value=d.path;
    name.oninput=()=>{
      d.renamed=true;d.name=name.value;const m=d.name.match(/^[^.]+\.(.+)$/);
      if(!image&&m&&m[1].toLowerCase()!==d.ext){
        d.ext=m[1].toLowerCase();ext.value=d.ext;
        const candidate=options.find(t=>t.id===d.ext);
        d.template=isOffice(candidate)&&d.edited?null:candidate||null;
        updateIdentity();
      }
      if(!image&&!d.edited){d.value=templateText(d.template,d.name,clock);contentArea()}
      err.textContent='';
    };
    ext.onchange=()=>changeFormat(ext.value);paths.onchange=()=>{d.path=paths.value;err.textContent=''};
    form.onsubmit=ev=>{ev.preventDefault();
      let n=name.value.trim();const suffix=ext.value.trim().replace(/^\.+/,'');
      if(!n||/[/:\\\x00-\x1f]/.test(n)||n==='.'||n==='..'||n.endsWith('.')){err.textContent='请输入有效的文件名。';name.focus();return}
      if(!suffix||/\s|[/\\:]|\.\.|\.$/.test(suffix)){err.textContent='请填写有效的文件格式。';ext.focus();return}
      if(image && !n.toLowerCase().endsWith('.png')){err.textContent='图像文件名需要使用 .png 后缀。';name.focus();return}
      if(!n.includes('.'))n+='.'+suffix;
      if(childOf(d.path,n)){err.textContent='此位置已有同名项目。请修改文件名。';name.focus();return}
      d.name=n;(folders[d.path] ||= []).push(file(n,image?'840 KB':Math.max(1,Math.ceil(new Blob([d.value]).size/1024))+' KB',d.value));finish(true);
    };
    form.querySelector('[data-cancel]').onclick=()=>finish(false);
    form.onkeydown=ev=>{if(ev.isComposing)return;if(ev.key==='Escape'){ev.preventDefault();finish(false)}if(ev.key==='Enter'&&(ev.metaKey||ev.ctrlKey)){ev.preventDefault();form.requestSubmit()}};
    onceFocused(name);requestAnimationFrame(()=>name.setSelectionRange(0,Math.max(0,d.name.lastIndexOf('.'))));
  }
  views.create=createView;
  const groups=['全部','动作','模板','常用位置','设置'];
  const settings=[['模板与类型','types'],['创建','creation'],['文件与文件夹工具','tools'],['资源工具','resources'],['打开方式','apps'],['常用文件（夹）','favorites'],['文件抽屉','drawer'],['快捷指令','shortcuts'],['启动器','launchers'],['通用','general'],['Finder 与文件夹','folders'],['文件访问','access'],['关于','about']];
  const savedFavorites=()=>views.savedFavorites?.()||[];
  function favoritePicker() {
    FM.dialog('搜索常用文件（夹）','<div class="fp-favorite"><label class="fp-filter">'+i('search',15)+'<input type="search" aria-label="搜索常用文件或文件夹" placeholder="按名称或路径搜索…"></label><div class="fp-fav-results" aria-label="已存位置" role="listbox"></div><div class="fp-favorite-foot"><button data-open>直接打开文件</button><button data-locate class="fp-primary">在 Finder 中定位</button></div></div>',dlg=>{
      const box=dlg.querySelector('.fp-favorite'), input=box.querySelector('input'), list=box.querySelector('.fp-fav-results'),open=box.querySelector('[data-open]'),locate=box.querySelector('[data-locate]');
      let index=0;
      const items=()=>savedFavorites().filter(x=>match(x.title+' '+x.path,input.value));
      const selected=()=>items()[index];
      function draw(){
        const rows=items(),current=selected();
        list.innerHTML=rows.map((x,n)=>'<button role="option" type="button" data-favorite="'+n+'" aria-selected="'+(index===n)+'">'+(x.kind==='folder'?glyph(dir(''),24):doc(x.title,24))+'<span>'+e(x.title)+'<small>'+e(x.path)+'</small></span></button>').join('')||'<p>没有匹配的常用位置。</p>';
        open.disabled=!current||current.kind!=='file';locate.disabled=!current;
      }
      function activate(direct=false){
        const item=selected();if(!item)return;
        const fileParent=item.path.slice(0,item.path.lastIndexOf('/')),target=childOf(fileParent,item.title);
        if((item.kind==='file'&&!target)||(item.kind==='folder'&&!Object.hasOwn(folders,item.path))){FM.toast('这个示例位置已不可用。');return}
        FM.closeDialog();
        if(direct&&item.kind==='file'){FM.dialog(item.title,previewContent(target));return}
        finderTarget=item.kind==='folder'?item.path:fileParent;finderSelection=item.kind==='folder'?'':item.title;finderMode='window';FM.go('finder');
      }
      input.oninput=()=>{index=0;draw()};list.onclick=ev=>{const b=ev.target.closest('button');if(b){index=Number(b.dataset.favorite);draw();input.focus()}};
      open.onclick=()=>activate(true);locate.onclick=()=>activate();
      box.onkeydown=ev=>{if(ev.isComposing)return;if(['ArrowUp','ArrowDown'].includes(ev.key)&&items().length){ev.preventDefault();index=(index+(ev.key==='ArrowDown'?1:-1)+items().length)%items().length;draw()}if(ev.key==='Enter'&&ev.target===input){ev.preventDefault();activate()}};
      draw();input.focus();
    });
  }
  views.openFavorites=favoritePicker;
  const results=()=>[
    {title:'新建文件…',group:1,icon:'plus',sub:'选择格式并创建文件',mode:'text'},
    {title:'从剪贴板新建…',group:1,icon:'copy',sub:'将剪贴板文字放入草稿',mode:'clipboard'},
    {title:'图片粘贴为文件…',group:1,icon:'image',sub:'将剪贴板图像保存为 PNG',mode:'image'},
    ...activeTemplates().map(t=>({title:t.name,ext:t.ext,templateId:t.id,group:2,sub:'.'+t.ext+' 文件模板'})),
    ...savedFavorites().map(t=>({...t,group:3,icon:t.kind==='folder'?'folder':'file',sub:t.path.replace(root,'~')})),
    ...settings.map(([title,pane])=>({title,pane,group:4,icon:'settings',sub:'FileMint 设置'}))
  ];
  function searchView(host) {
    host.innerHTML='<div class="fp-stage fp-center"><section class="fp-window fp-search" aria-label="快速搜索"><header class="fp-search-head">'+i('search',26)+'<input type="search" placeholder="搜索 FileMint…" aria-label="搜索 FileMint">'+button('close','x','关闭快速搜索')+'</header><nav class="fp-scopes" aria-label="搜索类别"></nav><div class="fp-results" role="listbox" aria-label="搜索结果"></div><footer class="fp-search-foot"><span>'+kb('↑')+kb('↓')+' 选择</span><span>'+kb('esc')+' 关闭</span><div class="fp-spacer"></div><button type="button" data-run></button></footer></section></div>';
    const box=host.querySelector('.fp-search'),input=box.querySelector('input'),list=box.querySelector('.fp-results'),scopes=box.querySelector('.fp-scopes'),run=box.querySelector('[data-run]');
    const close=()=>closeScene(host,'打开快速搜索','search',()=>searchView(host));
    const found=()=>results().filter(x=>(!search.scope||x.group===search.scope)&&((search.scope||search.query.trim())||[1,3].includes(x.group))&&match([x.title,x.sub,x.group===4?x.pane:'',x.ext].join(' '),search.query));
    const execute=x=>{
      if(!x)return;
      if(x.group===3&&(x.kind==='folder'?!Object.hasOwn(folders,x.path):!childOf(x.path.slice(0,x.path.lastIndexOf('/')),x.title))){
        FM.toast('这个示例位置已不可用。');return;
      }
      search.query='';search.scope=0;search.selected=0;
      if(x.group===1||x.group===2)openDraft({source:'search',mode:x.mode,ext:x.ext,templateId:x.templateId});
      if(x.group===4)views.openSettings?views.openSettings(x.pane):FM.go('settings');
      if(x.group===3){finderTarget=x.kind==='folder'?x.path:x.path.slice(0,x.path.lastIndexOf('/'));finderSelection=x.kind==='folder'?'':x.title;finderMode='window';FM.go('finder')}
    };
    const render=()=>{
      const items=found();if(search.selected>=items.length)search.selected=0;
      scopes.innerHTML=groups.map((g,index)=>'<button type="button" aria-pressed="'+(index===search.scope)+'" data-scope="'+index+'">'+e(g)+'<small>⌘'+(index+1)+'</small></button>').join('');
      let group=0;list.innerHTML=items.map((item,idx)=>{
        const change=item.group!==group;group=item.group;
        return (change?'<div class="fp-group">'+e(!search.scope&&!search.query&&group===1?'建议操作':groups[group])+'</div>':'')+'<button type="button" role="option" aria-selected="'+(idx===search.selected)+'" id="fp-result-'+idx+'" tabindex="-1" data-result="'+idx+'"><span class="fp-result-icon group-'+item.group+'">'+(item.ext?FM.doc(item.ext,26):i(item.icon,19))+'</span><span class="fp-result-info"><b>'+e(item.title)+'</b><small>'+e(item.sub)+'</small></span>'+(idx===search.selected?'<span class="fp-return">'+i('return',15)+'</span>':'')+'</button>';
      }).join('')||'<div class="fp-empty">'+i('search',26)+'<b>没有匹配的结果</b><button data-clear>清除搜索</button></div>';
      const selected=items[search.selected];
      if(selected)input.setAttribute('aria-activedescendant','fp-result-'+search.selected);else input.removeAttribute('aria-activedescendant');
      run.disabled=!selected;run.innerHTML=e(selected?.group===4?'打开设置':selected?.group===3?'在 Finder 中定位':'创建文件')+' '+kb('↩');
    };
    input.value=search.query;input.oninput=()=>{search.query=input.value;search.selected=0;render()};
    const setScope=s=>{search.scope=s;search.selected=0;render();input.focus()};
    scopes.onclick=ev=>{const b=ev.target.closest('button');if(b)setScope(Number(b.dataset.scope))};
    list.onclick=ev=>{const b=ev.target.closest('button');if(b?.hasAttribute('data-clear')){input.value='';input.oninput();input.focus()}else if(b)execute(found()[Number(b.dataset.result)])};
    run.onclick=()=>execute(found()[search.selected]);box.querySelector('[data-act="close"]').onclick=close;
    host.querySelector('.fp-stage').onclick=ev=>{if(ev.target===ev.currentTarget)close()};
    box.onkeydown=ev=>{if(ev.isComposing)return;const cmd=ev.metaKey||ev.ctrlKey;
      if(cmd&&/^[1-5]$/.test(ev.key)){ev.preventDefault();setScope(Number(ev.key)-1);return}
      if(ev.key==='Escape'){ev.preventDefault();close();return}
      if(ev.target!==input)return;
      const items=found();
      if(['ArrowUp','ArrowDown'].includes(ev.key)&&items.length){ev.preventDefault();search.selected=(search.selected+(ev.key==='ArrowDown'?1:-1)+items.length)%items.length;render();list.querySelector('[aria-selected="true"]')?.scrollIntoView({block:'nearest'})}
      if(ev.key==='Enter'){ev.preventDefault();execute(items[search.selected])}
    };
    render();onceFocused(input);requestAnimationFrame(()=>input.select());
  }
  views.search=searchView;
  function finderView(host) {
    let selected=finderSelection, group='create', visible=finderMode!=='window';
    function render() {
      host.innerHTML='<div class="fp-stage fp-center"><section class="fp-finder-wrap" aria-label="Finder 和菜单栏"><div class="fp-menu-mode"><button type="button" data-mode="context" aria-pressed="'+(finderMode!=='menubar')+'">'+i('folder',15)+'Finder 右键菜单</button><button type="button" data-mode="menubar" aria-pressed="'+(finderMode==='menubar')+'">'+i('list',15)+'FileMint 菜单栏</button></div><div class="fp-finder-frame fp-window"><header class="fp-finder-title">'+FM.traffic()+'<span>'+glyph(dir(''),22)+e(base(finderTarget))+'</span><button title="打开菜单" aria-label="打开菜单" data-act="showmenu">'+i('more',18)+'</button></header><div class="fp-finder-shelf">'+(folders[finderTarget]||[]).map(item=>'<button data-item="'+e(item.name)+'" aria-pressed="'+(item.name===selected)+'">'+glyph(item,45)+'<span>'+e(item.name)+'</span></button>').join('')+'</div><div class="fp-native-menus" '+(!visible?'hidden':'')+'></div></div></section></div>';
      const wrap=host.querySelector('.fp-finder-wrap'),menus=wrap.querySelector('.fp-native-menus'),frame=wrap.querySelector('.fp-finder-frame');
      const section=(rows)=>rows.map(r=>r===null?'<hr>':'<button type="button" data-native="'+e(r[0])+'" class="'+(r[0]===group?'fp-menu-selected':'')+'">'+(r[3]?i(r[3],14):'<span class="fp-menu-spacer"></span>')+'<span>'+e(r[1])+'</span>'+(r[2]?'<small>'+e(r[2])+'</small>':'')+'</button>').join('');
      const favorites=savedFavorites().sort((a,b)=>Number(b.pinned)-Number(a.pinned)).slice(0,10);
      const actionRows = {
        create:[['draft','新建文件…','','plus'],['clip','从剪贴板新建…','','copy'],['img','图片粘贴为文件…','','image'],null,...activeTemplates().filter(t=>t.placement==='二级菜单').map(t=>['quick-'+t.id,t.name+' (.'+t.ext+')'])],
        tools:[...(childOf(finderTarget,selected)?.kind==='file'?[['info','文件信息…','','info']]:[]),...(childOf(finderTarget,selected)?.kind==='file'?[['default','更改默认打开方式…','','grid']]:[]),...(selected?[null,['delete','永久删除…','','trash']]:[])],
        resource:[['resource-action','打开资源工具…','','image']],
        favs:[...favorites.map((x,n)=>['fav-item-'+n,x.title,'',x.kind==='folder'?'folder':'file']),...(favorites.length?[null]:[]),['fav-find','搜索全部…','','search']]
      };
      function draw() {
        menus.hidden=!visible;if(!visible)return;
        const bar=finderMode==='menubar';
        const entries=bar?[['search','快速搜索…','','search'],['drawer','文件抽屉','','sidebar'],null,['draft','新建文件…','⌘N','plus'],['clip','从剪贴板新建…','','copy'],['img','图片粘贴为文件…','','image'],['favs','常用文件（夹）','›','folder'],null,['settings','打开 FileMint…','⌘,','settings'],['update','检查更新…','','refresh'],['help','使用指南','','file'],null,['quit','退出 FileMint','⌘Q']]:[
          ['open','打开'],['getinfo','显示简介'],null,['create','新建文件','›','plus'],...activeTemplates().filter(t=>t.placement==='主菜单').map(t=>['quick-'+t.id,t.name+' (.'+t.ext+')']),...(selected?[['tools','文件与文件夹工具','›','settings']]:[]),...(selected==='北岸勘景.jpg'?[['resource','资源工具','›','image']]:[]),['favs','常用文件（夹）','›','folder']
        ];
        if(!entries.some(r=>r?.[0]===group))group='';
        menus.classList.toggle('fp-menubar-menu',bar);
        menus.innerHTML='<div class="fp-os-menu" aria-label="'+(bar?'菜单栏':'Finder 菜单')+'">'+section(entries)+'</div>'+(actionRows[group]?'<div class="fp-os-menu fp-os-child" aria-label="子菜单">'+section(actionRows[group])+'</div>':'');
      }
      function invoke(id) {
        if(actionRows[id]){group=id;draw();menus.querySelector('.fp-os-child button')?.focus({preventScroll:true});return}
        if(['draft','clip','img'].includes(id)){openDraft({source:'finder',path:finderMode==='menubar'?home:finderTarget,mode:id==='img'?'image':id==='clip'?'clipboard':'text'});return}
        if(id.startsWith('quick-')){
          const t=activeTemplates().find(x=>x.id===id.slice(6));if(!t)return;
          const ext=t.ext,stem=t.filename.substring(0,t.filename.length-ext.length-1)||'未命名';
          let n=t.filename,k=2;while(childOf(finderTarget,n))n=stem+' '+(k++)+'.'+ext;
          (folders[finderTarget]||=[]).push(file(n,'1 KB',templateText(t,n,new Date())));selected=n;visible=false;render();FM.toast('示例 Finder 中已创建 '+n);return;
        }
        if(id==='default'){window.FMTools?.defaultApp(selected.split('.').pop());return}
        if(id==='delete'){const name=selected;window.FMTools?.deleteSelection([name],()=>{folders[finderTarget]=folders[finderTarget].filter(item=>item.name!==name);if(drawer.path===finderTarget&&drawer.selected===name)drawer.selected='';selected='';visible=false;render()});return}
        if(id==='info'){
          const item=childOf(finderTarget,selected);if(!item)return;
          FM.dialog('文件信息','<div class="fp-office">'+glyph(item,36)+'<div><b>'+e(item.name)+'</b><small>'+e(item.size||'文件夹')+'</small></div></div><p class="fp-path-text">'+e(join(finderTarget,item.name))+'</p><div class="fp-dialog-foot"><button data-checksum>打开校验值计算示例…</button></div>',dlg=>{
            dlg.querySelector('[data-checksum]').onclick=()=>{FM.closeDialog();FM.go('info')};
          });return
        }
        if(['search','drawer','settings'].includes(id)){FM.go(id);return}
        if(id==='resource-action'){FM.go('resource');return}
        if(id==='update'){views.openSettings?views.openSettings('about'):FM.go('settings');return}
        if(id==='fav-find'){favoritePicker();return}
        if(id.startsWith('fav-item-')){
          const t=favorites[Number(id.slice(9))];if(!t)return;
          const parent=t.path.slice(0,t.path.lastIndexOf('/'));
          if(t.kind==='folder'?!Object.hasOwn(folders,t.path):!childOf(parent,t.title)){FM.toast('这个示例位置已不可用。');return}
          finderTarget=t.kind==='folder'?t.path:parent;selected=t.kind==='folder'?'':t.title;finderMode='window';visible=false;render();return
        }
        if(id==='getinfo'||id==='open'){const item=childOf(finderTarget,selected);if(!item){visible=false;render();return}
          if(id==='open'&&item.kind==='folder'){finderTarget=join(finderTarget,item.name);visible=false;selected='';render();return}
          FM.dialog(item.name,id==='getinfo'?'<p>'+e(item.kind==='folder'?'文件夹':item.size)+' · '+e(finderTarget)+'</p>':previewContent(item));return
        }
        if(id==='help'){FM.dialog('使用指南','<p>正式菜单会使用默认浏览器打开与当前语言匹配的 FileMint 在线指南。</p>');return}
        if(id==='quit'){visible=false;closeScene(host,'打开 FileMint 菜单栏','list',()=>{finderMode='menubar';finderView(host)});return}
      }
      wrap.onclick=ev=>{
        const b=ev.target.closest('button');
        if(!b){if(!ev.target.closest('.fp-native-menus')){visible=false;draw()}return}
        if(b.dataset.mode){finderMode=b.dataset.mode;group=finderMode==='context'?'create':'';visible=true;render();return}
        if(b.dataset.act==='showmenu'){visible=!visible;draw();return}
        if(b.dataset.native){invoke(b.dataset.native);return}
        if(b.dataset.item){selected=b.dataset.item;visible=false;render()}
      };
      frame.oncontextmenu=ev=>{ev.preventDefault();const item=ev.target.closest('[data-item]');if(item)selected=item.dataset.item;finderMode='context';visible=true;group='create';render()};
      wrap.onkeydown=ev=>{
        if(ev.isComposing||!visible)return;
        const area=ev.target.closest('.fp-os-menu')||menus.querySelector('.fp-os-menu'),opts=[...(area?.querySelectorAll('button')||[])];
        if(ev.key==='Escape'){ev.preventDefault();if(group){group='';draw();menus.querySelector('button')?.focus()}else{visible=false;draw();frame.querySelector('[data-act="showmenu"]').focus()}}
        if(opts.length&&['ArrowDown','ArrowUp'].includes(ev.key)){ev.preventDefault();const idx=opts.indexOf(document.activeElement);opts[(idx+(ev.key==='ArrowDown'?1:-1)+opts.length)%opts.length].focus()}
        if(ev.key==='ArrowRight'&&actionRows[ev.target.dataset.native]){ev.preventDefault();invoke(ev.target.dataset.native)}
        if(ev.key==='ArrowLeft'&&area?.classList.contains('fp-os-child')){ev.preventDefault();const parent=group;group='';draw();menus.querySelector('[data-native="'+parent+'"]')?.focus()}
      };
      draw();
    }
    render();
  }
  views.finder=finderView;
})();
