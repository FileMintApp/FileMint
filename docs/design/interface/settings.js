/* FileMint settings concept. All examples stay in memory while the design is open. */
(() => {
  const pages = [
    ['文件创建', [
      ['types', '模板与类型', 'files', '管理新建文件时可用的模板与初始内容。'],
      ['creation', '创建行为', 'file-plus', '选择新建入口、命名规则和创建后的动作。']
    ]],
    ['扩展功能', [
      ['tools', '文件（夹）工具', 'wrench', '配置所选文件和文件夹的 Finder 操作。'],
      ['resources', '资源工具', 'image', '在本机处理图像，并选择 Finder 中可用的操作。'],
      ['apps', '使用 App 打开', 'app-window', '把常用 App 加入所选文件的打开菜单。'],
      ['favorites', '常用文件（夹）', 'star', '固定常用文件夹，或在 Finder 中定位已保存的文件。'],
      ['drawer', '文件抽屉', 'panel-right', '从屏幕边缘打开文件夹，查看和处理文件。'],
      ['shortcuts', '快捷指令', 'layers', '用系统快捷指令打开草稿或聚焦快捷搜索。'],
      ['launchers', '启动器', 'terminal', '为 Raycast 和 Alfred 配置可重复使用的命令。']
    ]],
    ['偏好设置', [
      ['general', '通用', 'sliders-horizontal', '设置外观、应用启动方式和全局快捷键。'],
      ['folders', 'Finder 与文件夹', 'folder', '管理 Finder 扩展和右键菜单出现的位置。'],
      ['access', '文件访问', 'lock', '查看和管理 FileMint 已保存的目录写入授权。'],
      ['about', '关于', 'info', '查看应用信息、更新与使用指南。']
    ]]
  ];
  const allPages = pages.flatMap(group => group[1]);
  const templateSeed = [
    ['brief', '项目简报', 'md', '项目简报.md', '# 项目简报\n\n## 项目目标\n- 明确交付范围\n- 确认关键节点', true],
    ['txt', '纯文本', 'txt', 'Untitled.txt', '', true],
    ['md', 'Markdown', 'md', 'Untitled.md', '# {{fileName}}\n', true],
    ['swift', 'Swift', 'swift', 'Untitled.swift', 'import Foundation\n', true],
    ['json', 'JSON', 'json', 'Untitled.json', '{}', true],
    ['html', 'HTML', 'html', 'Untitled.html', '<!doctype html>\n<html lang="en">\n</html>', true],
    ['css', 'CSS', 'css', 'Untitled.css', ':root {\n}', true],
    ['sh', 'Shell 脚本', 'sh', 'Untitled.sh', '#!/usr/bin/env bash\nset -euo pipefail', true],
    ...[['csv','CSV'],['yaml','YAML'],['xml','XML'],['js','JavaScript'],['ts','TypeScript'],['py','Python'],['sql','SQL']].map(([ext,name]) => [ext,name,ext,'Untitled.' + ext,'',false]),
    ['docx', 'Word 文档', 'docx', 'Untitled.docx', '', true],
    ['xlsx', 'Excel 工作簿', 'xlsx', 'Untitled.xlsx', '', true]
  ];
  const tools = ['拷贝名称','拷贝路径','拷贝文件内容','移动项目','永久删除','隔空投送','发送替身到桌面','批量重命名','文件信息','更改默认打开应用','文件可见性'];
  const resources = ['转换格式','压缩图像','调整尺寸','制作图标','拼接图像','识别文字','移除私密元数据'];
  const placements = ['二级菜单', '主菜单', '隐藏'];
  const freshTemplate = ([id,name,ext,filename,body,enabled]) => ({id,name,ext,filename,body,enabled,placement:'二级菜单'});
  const state = {
    page: 'types', selected: 'brief', filter: '全部模板', templates: templateSeed.map(freshTemplate), nextID: 1,
    checks: { previews:true, reveal:true, menuBar:true, updates:true, ext:true, apps:true, favorites:true, tools:true, resources:false, drawer:true, restore:true, glass:true, hints:true },
    values: { theme:'跟随系统', accent:'薄荷绿', position:'右侧', icons:'彩色', language:'简体中文' },
    catalog: { apps:['预览', '文本编辑'], favorites:['海岸手册','参考资料','现场记录.md'], folders:['~/Documents/海岸手册'], access:['~/Documents/海岸手册'] },
    searchFavorites: '', script: '', update:'尚未检查', defaults:{},
    drawerStart:'尚未选择', rootAccess:false, menuSymbols:{}, handoff:{}, pinned:['海岸手册'], favoritesFilter:'全部'
  };
  let mount;
  const esc = value => FM.esc(String(value));
  const icon = (name,size=16) => FM.icon(name,size);
  const action = (key,label,style='',glyph='',disabled=false) => '<button type="button" class="fs-btn '+style+'" data-s-action="'+esc(key)+'" '+(disabled?'disabled':'')+'>'+(glyph?icon(glyph,15):'')+esc(label)+'</button>';
  const row = (label, detail, control) => '<div class="fs-setting-row"><div class="fs-caption"><strong>'+esc(label)+'</strong>'+(detail?'<small>'+esc(detail)+'</small>':'')+'</div><div class="fs-trailing">'+control+'</div></div>';
  const section = (title, body, note='') => '<section class="fs-section"><h3>'+esc(title)+'</h3><div class="fs-rows">'+body+'</div>'+(note?'<p class="fs-note">'+esc(note)+'</p>':'')+'</section>';
  const toggle = (key,label,value=state.checks[key],disabled=false) => '<button type="button" class="fs-switch" role="switch" aria-label="'+esc(label)+'" aria-checked="'+!!value+'" data-s-check="'+esc(key)+'" '+(disabled?'disabled':'')+'><span></span></button>';
  const choose = (key,title,options,value=state.values[key],disabled=false) => '<select class="fs-select" aria-label="'+esc(title)+'" data-s-choose="'+esc(key)+'" '+(disabled?'disabled':'')+'>'+options.map(x=>'<option '+(x===value?'selected':'')+'>'+esc(x)+'</option>').join('')+'</select>';
  const muted = s => '<span class="fs-muted">'+esc(s)+'</span>';
  const selectedTemplate = () => state.templates.find(t=>t.id===state.selected);
  const options = (items,value) => items.map(x=>'<option '+(x===value?'selected':'')+'>'+esc(x)+'</option>').join('');
  const nav = id => { if(!allPages.some(p=>p[0]===id))return; state.page=id; render(); };
  const logo = size => '<img class="fs-app-icon" src="images/icon.png" width="'+size+'" height="'+size+'" alt="">';
  const navButton = p => '<button type="button" class="fs-nav-item" data-s-nav="'+p[0]+'" '+(state.page===p[0]?'aria-current="page"':'')+'>'+icon(p[2],15)+'<span>'+p[1]+'</span></button>';
  function sidebar() {
    return '<aside class="fs-sidebar"><div class="fs-window-controls">'+FM.traffic()+'</div><div class="fs-brand">'+logo(37)+'<b>FileMint</b></div><nav class="fs-nav" aria-label="设置页面">'+pages.map(([section,items])=>'<div class="fs-nav-group"><h3>'+section+'</h3>'+items.map(navButton).join('')+'</div>').join('')+'</nav><div class="fs-nav-foot"><div class="fs-split">'+action('draft','新建文件','', 'file-plus')+'<span class="fs-key">⌘N</span><button type="button" data-s-action="draft-more" aria-label="更多新建操作">'+icon('chevron-down',12)+'</button></div><button class="fs-extension" data-s-nav="folders"><i class="'+(state.checks.ext?'on':'')+'"></i>Finder 扩展'+(state.checks.ext?'已启用':'待启用')+'</button></div></aside>';
  }
  function filterTemplates(){
    return state.templates.filter(t=>state.filter==='全部模板'||(state.filter==='已启用'?t.enabled:!t.enabled));
  }
  function templateRows() {
    const active=selectedTemplate();
    const items=filterTemplates();
    return '<div class="fs-template-grid"><section class="fs-library" aria-label="模板列表"><div class="fs-library-head">'+choose('filter','筛选模板',['全部模板','已启用','已停用'],state.filter)+'<span class="fs-count">'+items.length+'</span></div><div class="fs-template-list">'+(items.map(t=>'<button type="button" class="fs-type-row" data-s-template="'+esc(t.id)+'" aria-pressed="'+(state.selected===t.id)+'">'+typeIcon(t)+'<span class="fs-type-title"><b>'+esc(t.name)+'</b><small>'+esc('.'+t.ext)+'</small></span>'+(t.enabled?'<i class="fs-enabled" aria-label="已启用"></i>':'<span class="fs-off-label">停用</span>')+'</button>').join('')||'<div class="fs-empty">没有符合条件的模板</div>')+'</div><div class="fs-library-foot"><span>'+state.templates.filter(t=>t.enabled).length+' 个已启用</span>'+action('manage-types','管理','fs-flat','more-horizontal')+'</div></section>'+ (active?inspector(active):'<div class="fs-empty">选择一个模板以查看详情</div>')+'</div>';
  }
  function inspector(t) {
    const office = ['xlsx','docx'].includes(t.ext);
    const content = t.body.replaceAll('{{fileName}}', t.filename.replace(/\.[^.]*$/,''));
    const lines = content.trimEnd().split('\n').slice(0,6);
    const artwork = '<div class="fs-artboard"><div class="fs-page-sheet"><span class="fs-page-format">'+esc(t.ext.toUpperCase())+'</span>'+lines.map(s=>'<span class="fs-paper-line '+(s.startsWith('#')?'header':'')+'">'+(s?esc(s):'&nbsp;')+'</span>').join('')+(!content.trim()?'<i class="fs-blank-lines" aria-hidden="true"></i>':'')+'</div></div>';
    return '<section class="fs-inspector"><div class="fs-inspect-head"><span>'+esc(office?'Office 文档模板':'文本模板')+'</span><h3>'+esc(t.name)+'</h3></div>'+
      (state.checks.previews?'<figure class="fs-preview"><figcaption>内容预览</figcaption>'+artwork+'</figure>':'')+
      '<div class="fs-inspect-props">'+row('默认文件名','', '<code>'+esc(t.filename)+'</code>')+row('Finder 菜单','',choose('placement','模板的 Finder 菜单位置',placements,t.placement,!t.enabled))+row('启用模板','',toggle('template','启用模板',t.enabled))+'</div><div class="fs-inspect-foot">'+action('edit','编辑模板','fs-primary','pencil')+action('copy','复制','', 'copy')+'</div></section>';
  }
  function toolPage(isResource) {
    const key=isResource?'resources':'tools', list=isResource?resources:tools, on=state.checks[key];
    const toolRows=list.map((name,i)=>{
      const id=key+i, enabled=state.checks[id]??(isResource||i<2);
      return row(name,'',glyphControl(id,name,!on||!enabled)+choose('place-'+id,name+'菜单位置',placements.slice(0,2),state.values['place-'+id],!on||!enabled)+toggle(id,'启用'+name,enabled,!on));
    }).join('');
    const settings=isResource?'<details class="fs-reveal"><summary>菜单操作 <span>'+list.filter((_,i)=>state.checks[key+i]??true).length+' / '+list.length+' 已启用</span></summary>'+toolRows+'</details>':toolRows;
    let html=section('Finder 菜单',row(isResource?'启用资源工具菜单':'启用文件（夹）工具菜单','在匹配的 Finder 选区中显示。',glyphControl(key,'根菜单',!on)+toggle(key,'启用菜单'))+settings);
    if(isResource) html+=section('使用工具',resources.map((name,i)=>row(name,'',action('resource-'+['convert','compress','resize','icons','stitch','ocr','privacy'][i],'打开…'))).join(''),'所有示例均在本地预览。');
    else html+=section('工作区', row('批量重命名','检查新旧名称后，再确认应用。', action('scene-rename','查看示例'))+row('文件信息','查看属性，按需计算校验值。',action('scene-info','查看示例')));
    return html;
  }
  const favoritePaths = {
    '海岸手册':'/Users/studio/Documents/海岸手册','参考资料':'/Users/studio/Documents/参考资料','现场记录.md':'/Users/studio/Documents/海岸手册/现场记录.md',
    '交付文件':'/Users/studio/Documents/海岸手册/交付文件','下载':'/Users/studio/Downloads','阅读须知.txt':'/Users/studio/Documents/海岸手册/阅读须知.txt'
  };
  function favoritesSnapshot() {
    return state.catalog.favorites.map(title=>({title,path:favoritePaths[title],kind:title.includes('.')?'file':'folder',pinned:state.pinned.includes(title)}));
  }
  function favoriteSettings() {
    const list=favoritesSnapshot();
    const items=list.map((item,index)=>[item,index]).filter(([item])=>(state.favoritesFilter==='全部'||(state.favoritesFilter==='文件夹'&&item.kind==='folder')||(state.favoritesFilter==='文件'&&item.kind==='file')||(state.favoritesFilter==='已固定'&&item.pinned))&&(item.title+' '+item.path).toLowerCase().includes(state.searchFavorites.toLowerCase()));
    const filter='<div class="fs-favorite-filters"><label class="fs-find">'+icon('search',15)+'<input data-s-query value="'+esc(state.searchFavorites)+'" placeholder="搜索名称或路径" aria-label="搜索收藏位置"></label>'+choose('favoriteFilter','筛选收藏',['全部','文件夹','文件','已固定'],state.favoritesFilter)+'</div>';
    return '<section class="fs-section"><div class="fs-section-bar"><h3>已保存的位置</h3>'+action('add-favorites','添加位置','fs-flat','plus')+'</div>'+filter+'<div class="fs-rows">'+(items.length?items.map(([item,i])=>row(item.title,item.path.replace('/Users/studio','~'),action('pin-'+i,item.pinned?'取消固定':'固定','fs-small','pin')+action('remove-favorites-'+i,'移除','fs-small'))).join(''):'<div class="fs-empty">没有匹配的收藏</div>')+'</div></section>';
  }
  function collection(key,title,addTitle) {
    const items=state.catalog[key];
    const matches=items.map((value,i)=>[value,i]);
    return '<section class="fs-section"><div class="fs-section-bar"><h3>'+title+'</h3>'+action('add-'+key,addTitle,'fs-flat','plus')+'</div><div class="fs-rows">'+(matches.length?matches.map(([value,i])=>row(value,key==='apps'?'/Applications/'+value+'.app':key==='access'?'已保存目录授权':'菜单显示范围',(key==='apps'?choose('app-'+i,'应用的菜单位置',placements.slice(0,2)):'')+action('remove-'+key+'-'+i,'移除','fs-small'))).join(''):'<div class="fs-empty">'+'尚无已保存的项目'+'</div>')+'</div></section>';
  }
  function appearance() {
    return section('外观',row('外观模式','',choose('theme','外观模式',['跟随系统','浅色','深色']))+row('强调色','', '<span class="fs-swatch"></span>'+choose('accent','强调色',['薄荷绿','海洋蓝','柔和紫','琥珀色','青色','靛蓝','苔绿','珊瑚色','玫瑰色','岩灰','自定义…']))+row('Finder 菜单图标','',choose('icons','Finder 菜单图标',['彩色','系统单色']))+row('界面语言','此设计稿提供简体中文。',muted('简体中文')))+
      section('启动与更新',row('登录时启动','',toggle('login','登录时启动'))+row('显示菜单栏图标','',toggle('menuBar','显示菜单栏图标'))+row('自动检查更新','每周检查一次。',toggle('updates','自动检查更新')))+
      section('快捷搜索',row('全局快捷键','FileMint 运行时可用。',action('record',''+(state.values.shortcut||'⌃⌥K'),'fs-mono','',!state.checks.global)+toggle('global','启用快捷搜索全局快捷键'))+row('快捷搜索面板','',action('scene-search','打开搜索','', 'search')));
  }
  function drawer() {
    const on=state.checks.drawer;
    const positions=['左上','顶部','右上','左侧','','右侧','左下','底部','右下'];
    const grid='<div class="fs-position" aria-label="抽屉出现位置">'+positions.map(p=>p?'<button aria-label="'+p+'" title="'+p+'" data-s-position="'+p+'" aria-pressed="'+(state.values.position===p)+'" '+(on?'':'disabled')+'></button>':'<span></span>').join('')+'</div>';
    return section('文件抽屉',row('启用文件抽屉','在菜单栏和「文件」菜单中显示。',action('scene-drawer','打开抽屉','', 'panel-right',!on)+toggle('drawer','启用文件抽屉')))+
      section('打开行为',row('默认位置',state.drawerStart,action('start-folder','选择文件夹…','', '',!on))+row('记住上次位置','',toggle('restore','记住上次位置',state.checks.restore,!on)))+
      section('外观与预览',row('出现位置',state.values.position,grid)+row('展开动画','',choose('anim','展开动画',['滑动','缩放','神奇效果'],state.values.anim,!on))+row('毛玻璃','',toggle('glass','毛玻璃',state.checks.glass,!on))+row('自动预览小文件','超过 50 MB 或大小未知时，按空格预览。',toggle('previewFiles','自动预览小文件',state.checks.previewFiles,!on)))+
      section('访问与快捷键',row('磁盘根目录','根目录及子目录的读写受 macOS 权限限制。',state.rootAccess?muted('已授权'):action('root','授权根目录…','','',!on))+row('显示快捷键提示','',toggle('hints','显示快捷键提示',state.checks.hints,!on)));
  }
  function integration(isLauncher) {
    const title=isLauncher?'启动器命令':'快捷指令动作';
    return section(title, row('新建项目笔记','选择模板和目录，每次只输入笔记名。',action('workflow-note','配置…'))+(!isLauncher?row('保存工作流文本','将上一步的文本传入文件草稿。',action('workflow-text','查看步骤')):'')+row('显示快捷搜索','保留当前的未完成查询。',action('scene-search','预览')))+
      (isLauncher?section('自定义命令',row('Raycast 脚本',state.script||'尚无示例脚本。',action('workflow-script',state.script?'编辑…':'配置命令…'))+row('Alfred 工作流','通过 FileMint 链接打开草稿。',action('workflow-alfred','查看步骤'))):'')+
      (state.handoff[isLauncher?'launcher':'shortcut']?section('继续接入',row(state.handoff[isLauncher?'launcher':'shortcut'],isLauncher?'在 Raycast 的 Script Commands 中添加脚本所在目录，再搜索命令名称。':'在「快捷指令」中添加 FileMint 创建动作，绑定模板和目标文件夹，运行后检查草稿。','')):'')+
      section('目录与兼容性',row('长期复用目录访问','为固定工作流授权其目标文件夹。',action('access','文件访问'))+row('系统要求','需要 macOS 13.3 或更高版本，并已登录桌面。',''));
  }
  function about(){
    const project='https://github.com/FileMintApp/FileMint';
    const link=(title,url)=>'<a class="fs-link" target="_blank" rel="noreferrer" href="'+url+'">'+title+' ↗</a>';
    return '<div class="fs-about">'+logo(66)+'<div><h3>FileMint</h3><span>版本 0.8.4（33）</span></div></div>'+
      section('更新',row('软件更新',state.update,action('update','检查更新','', 'refresh-cw')))+section('制作人员',row('开发者','',muted('XiaoDaiGua-Ray · GPT-Astra'))+row('版权','',muted('© XiaoDaiGua-Ray'))+row('特别感谢','协助 Developer ID 签名与 Apple 公证。',link('阿逼','https://github.com/bibinocode')))+section('支持',row('在线使用指南','',link('打开指南','https://filemintapp.github.io/FileMint/guide.html'))+row('项目与条款','',link('项目',project)+link('许可证',project+'/blob/main/LICENSE')+link('隐私',project+'/blob/main/PRIVACY.md')));
  }
  function otherPage(id) {
    switch(id){
      case 'general': return appearance();
      case 'drawer': return drawer();
      case 'creation': return section('Finder 菜单',['新建文件…','从剪贴板新建文本','粘贴图像文件'].map((n,i)=>row(n,'',glyphControl('creation'+i,n)+choose('create-place'+i,n,placements))).join(''))+section('快速创建',row('遇到同名文件时','',choose('clash','命名冲突',['自动编号','报告冲突'])))+section('创建后',row('启用模板预览','在模板详情中显示示例内容。',toggle('previews','启用模板预览'))+row('按模板打开文件','',toggle('autoOpen','按模板打开文件'))+row('在 Finder 中显示','',toggle('reveal','在 Finder 中显示')));
      case 'tools': return toolPage(false);
      case 'resources': return toolPage(true);
      case 'apps': return section('Finder 菜单',row('使用 App 打开','在所选文件或文件夹的菜单中列出已配置 App。',glyphControl('apps','使用 App 打开')+toggle('apps','使用 App 打开')))+collection('apps','已配置 App','添加 App');
      case 'favorites': return section('Finder 菜单',row('显示收藏位置','',glyphControl('favorites','收藏位置')+toggle('favorites','显示收藏位置')))+favoriteSettings();
      case 'shortcuts': return integration(false);
      case 'launchers': return integration(true);
      case 'folders': return section('Finder 扩展',row(state.checks.ext?'扩展已启用':'等待启用','系统设置管理 Finder 扩展。',action('extension','扩展设置…')))+collection('folders','额外的菜单文件夹','添加文件夹')+section('目录授权',row('文件访问','单独管理操作文件时使用的目录写入授权。',action('access','查看授权')));
      case 'access': return collection('access','已授权目录','授权其他目录')+section('个人目录',row('授权个人目录','仅在主动选择并确认后授予访问。',action('home','授权个人目录…','','',state.catalog.access.includes('~'))));
      case 'about': return about();
      default: return '';
    }
  }
  function render(keep=false) {
    if(!mount?.isConnected)return;
    const current=allPages.find(p=>p[0]===state.page);
    const group=pages.find(g=>g[1].some(p=>p[0]===state.page))[0];
    const revealOpen=keep&&mount.querySelector('.fs-reveal')?.open;
    const menuScroll=mount.querySelector('.fs-nav')?.scrollTop||0;
    const listScroll=keep?mount.querySelector('.fs-template-list')?.scrollTop||0:0;
    const pageScroll=keep?mount.querySelector('.fs-body')?.scrollTop||0:0;
    mount.innerHTML=sidebar()+'<div class="fs-detail"><div class="fs-mobile-nav">'+choose('page','设置导航',allPages.map(p=>p[1]),current[1])+'</div><header class="fs-header"><div class="fs-breadcrumb">'+esc(group)+'</div><div class="fs-title-line"><div><h2>'+esc(current[1])+'</h2><p>'+esc(current[3])+'</p></div>'+(state.page==='types'?action('new','新建模板','fs-primary','plus'):'')+'</div></header><div class="fs-body '+(state.page==='types'?'is-types':'')+'">'+(state.page==='types'?templateRows():otherPage(state.page))+'</div></div>';
    mount.querySelector('.fs-nav').scrollTop=menuScroll;
    if(state.page==='types')mount.querySelector('.fs-template-list').scrollTop=listScroll;
    mount.querySelector('.fs-body').scrollTop=pageScroll;
    if(revealOpen&&mount.querySelector('.fs-reveal'))mount.querySelector('.fs-reveal').open=true;
  }
  function sheet(title,body,commitLabel,commit,bind) {
    FM.dialog(title,'<form class="fs-form">'+body+'<footer><button class="fs-btn" type="button" data-dismiss>取消</button><button class="fs-btn fs-primary" type="submit">'+esc(commitLabel)+'</button></footer></form>', d=>{
      const form=d.querySelector('.fs-form');
      if(bind)bind(d);
      form.querySelector('[data-dismiss]').onclick=()=>FM.closeDialog();
      form.onsubmit=e=>{e.preventDefault(); if(!form.reportValidity())return; commit(new FormData(form)); FM.closeDialog(); render(true);};
    });
  }
  const input = (key,title,value='',placeholder='',pattern='') => '<label>'+esc(title)+'<input required name="'+esc(key)+'" value="'+esc(value)+'" placeholder="'+esc(placeholder)+'" '+(pattern?'pattern="'+esc(pattern)+'"':'')+'></label>';
  const textField = (key,title,value) => '<label>'+esc(title)+'<textarea name="'+esc(key)+'" rows="5" spellcheck="false">'+esc(value)+'</textarea></label>';
  const symbolSamples = [['doc.text','file'], ['folder','folder'], ['star','star'], ['doc.on.doc','copy'], ['photo','image'], ['pencil','pencil'], ['terminal','terminal'], ['link','link']];
  function symbolMarkup(spec,size=19) {
    const match=symbolSamples.find(pair=>pair[0]===spec?.symbol);
    return icon(match?.[1]||'file',size);
  }
  function symbolFields(spec={}) {
    const mono=state.values.icons==='系统单色';
    return '<fieldset class="fs-symbol-field"><legend>菜单图标</legend><div class="fs-symbol-line"><div class="fs-symbol-live" aria-hidden="true"></div><label>SF Symbol<select name="symbol">'+options(['使用默认图标',...symbolSamples.map(s=>s[0])],spec.symbol||'使用默认图标')+'</select></label></div><div class="fs-colors"><label>主色<input type="color" name="primary" value="'+esc(spec.primary||'#39745b')+'" '+(mono?'disabled':'')+'></label><label>辅色<input type="color" name="secondary" value="'+esc(spec.secondary||'#cae0d0')+'" '+(mono?'disabled':'')+'></label><button type="button" class="fs-btn fs-reset">还原默认</button></div>'+(mono?'<p>系统单色模式保留已保存的颜色。</p>':'')+'</fieldset>';
  }
  function bindSymbols(d) {
    const field=d.querySelector('.fs-symbol-field');
    if(!field)return;
    const symbol=field.querySelector('[name=symbol]'), primary=field.querySelector('[name=primary]'), secondary=field.querySelector('[name=secondary]'), live=field.querySelector('.fs-symbol-live');
    const preview=()=>{ const mono=state.values.icons==='系统单色'; live.innerHTML=symbolMarkup({symbol:symbol.value},21);live.style.color=mono?'var(--ink)':primary.value;live.style.background=mono?'var(--hover)':secondary.value;};
    field.oninput=preview;
    field.querySelector('.fs-reset').onclick=()=>{symbol.selectedIndex=0;primary.value='#39745b';secondary.value='#cae0d0';preview();};preview();
  }
  const symbolDraft=(data,old={})=>({symbol:data.get('symbol'), primary:data.get('primary')||old.primary||'#39745b', secondary:data.get('secondary')||old.secondary||'#cae0d0'});
  const glyphColors = spec=>spec&&state.values.icons!=='系统单色'?' style="color:'+esc(spec.primary)+';background:'+esc(spec.secondary)+'"':'';
  const glyphControl=(id,label,inactive=false)=>'<button type="button" data-s-action="symbol-'+esc(id)+'" class="fs-glyph-control"'+glyphColors(state.menuSymbols[id])+' aria-label="'+esc('编辑'+label+'的菜单图标')+'" title="编辑菜单图标" '+(inactive?'disabled':'')+'>'+symbolMarkup(state.menuSymbols[id],14)+'</button>';
  function typeIcon(t) {
    if(!t.icon?.symbol||t.icon.symbol==='使用默认图标')return FM.doc(t.ext,32);
    const mono=state.values.icons==='系统单色';
    return '<span aria-hidden="true" class="fs-type-symbol" style="color:'+(mono?'var(--ink)':esc(t.icon.primary))+';background:'+(mono?'var(--hover)':esc(t.icon.secondary))+'">'+symbolMarkup(t.icon,19)+'</span>';
  }
  function editTemplate(mode) {
    const src=mode==='new'?null:selectedTemplate();
    if(mode!=='new'&&!src)return;
    const create=mode!=='edit';
    const label=mode==='edit'?'编辑模板':mode==='copy'?'复制模板':'新建模板';
    sheet(label,input('name','显示名称',(src?.name||'')+(mode==='copy'?' 副本':''),'例如：项目简报')+
      '<div class="fs-form-pair">'+input('ext','扩展名',src?.ext||'md','','[a-zA-Z0-9]+')+input('filename','默认文件名',src?.filename||'Untitled.md')+'</div>'+
      '<label>Finder 菜单<select name="placement">'+options(placements,src?.placement||'二级菜单')+'</select></label>'+
      (['docx','xlsx'].includes(src?.ext)?'<p>文档模板保留已关联的 Office 文档。</p>':textField('body','初始内容',src?.body||''))+'<details class="fs-symbol-details"><summary>自定义菜单图标</summary>'+symbolFields(src?.icon)+'</details>','保存模板',data=>{
        const t=create?{id:'custom-'+state.nextID++,enabled:src?.enabled??true}:src;
        Object.assign(t,{name:data.get('name').trim(),ext:data.get('ext').toLowerCase(),filename:data.get('filename').trim(),placement:data.get('placement'),body:data.get('body')||'',icon:symbolDraft(data,src?.icon)});
        if(create)state.templates.unshift(t);
        state.selected=t.id;state.filter='全部模板';FM.toast('已保存「'+t.name+'」');
      },bindSymbols);
  }
  function choices(title,items) {
    FM.dialog(title,'<div class="fs-choices">'+items.map(([label,,disabled])=>'<button type="button" class="fs-choice" '+(disabled?'disabled':'')+'>'+esc(label)+icon('chevron-right',13)+'</button>').join('')+'</div>',d=>d.querySelectorAll('.fs-choice').forEach((b,i)=>b.onclick=()=>{FM.closeDialog();items[i][1]();}));
  }
  function moveTemplate(by) {
    const i=state.templates.findIndex(t=>t.id===state.selected);
    if(i<0||i+by<0||i+by>=state.templates.length)return;
    const [t]=state.templates.splice(i,1);
    state.templates.splice(i+by,0,t);render(true);FM.toast('已调整「'+t.name+'」的位置');
  }
  function manageTypes() {
    const t=selectedTemplate(), i=state.templates.indexOf(t);
    const remove=()=>sheet('移除模板','<p>从模板库移除「'+esc(t.name)+'」？已创建的文件会保留。</p>','移除模板',()=>{
      state.templates=state.templates.filter(x=>x!==t);state.selected=filterTemplates()[0]?.id;
    });
    const restore=()=>sheet('恢复内置模板','<p>恢复 16 个内置模板的名称、内容和菜单位置，保留自定义模板。</p>','恢复',()=>{
      const builtins=templateSeed.slice(1).map(freshTemplate);
      const ids=new Set(builtins.map(b=>b.id));
      state.templates=[...state.templates.filter(x=>!ids.has(x.id)),...builtins];state.filter='全部模板';state.selected=state.templates[0].id;
    });
    choices('管理模板',[
      ['上移「'+(t?.name||'所选模板')+'」',()=>moveTemplate(-1),i<=0],
      ['下移「'+(t?.name||'所选模板')+'」',()=>moveTemplate(1),i<0||i===state.templates.length-1],
      ['设为此扩展名的默认模板',()=>{state.defaults[t.ext]=t.id;FM.toast('已设为 .'+t.ext+' 的默认模板');render(true);},!t?.enabled||state.defaults[t?.ext]===t?.id],
      ['移除所选模板…',remove,!t],
      ['导入示例模板包…',()=>sheet('审阅模板包','<p>示例包包含一份「会议纪要」文本模板。确认后加入模板库。</p>','导入模板',()=>{
        const item=freshTemplate(['custom-'+state.nextID++,'会议纪要','md','会议纪要.md','# 会议纪要\n\n## 待办事项',true]);
        state.templates.unshift(item);state.selected=item.id;state.filter='全部模板';
      })],['预览模板包导出…',()=>sheet('导出模板包','<p>所选模板会包含在模板包中。</p><label>模板<select name="template">'+options(state.templates.map(t=>t.name),t?.name)+'</select></label>','预览导出摘要',data=>FM.toast('已模拟导出「'+data.get('template')+'」的模板包')),!t],
      ['恢复内置模板…',restore]
    ]);
  }
  function folderChoice(title,values,accept) {
    sheet(title,'<p>选择一个示例位置。</p><label>文件夹<select name="path">'+options(values)+'</select></label>','选择',data=>accept(data.get('path')));
  }
  function openDraft(mode='text') {
    if(window.FMViews.openDraft)FMViews.openDraft({ext:'txt',source:'settings',mode});
    else FM.go('create');
  }
  function runAction(key) {
    if(key==='new'||key==='copy'||key==='edit')return editTemplate(key);
    if(key==='manage-types')return manageTypes();
    if(key==='draft')return openDraft();
    if(key==='draft-more')return choices('更多新建操作',[['从剪贴板新建文本',()=>openDraft('clipboard')],['粘贴图像文件',()=>openDraft('image')]]);
    if(key==='scene-rename'||key==='scene-info')return FMTools.open(key.slice(6),'tools');
    if(key.startsWith('scene-'))return FM.go(key.slice(6));
    if(key.startsWith('resource-'))return FMTools.open('resource','resources',key.slice(9));
    if(key.startsWith('symbol-')){const id=key.slice(7);return sheet('自定义菜单图标', symbolFields(state.menuSymbols[id]),'应用',data=>state.menuSymbols[id]=symbolDraft(data,state.menuSymbols[id]),bindSymbols);}
    if(key==='access')return nav('access');
    if(key.startsWith('pin-')){const v=state.catalog.favorites[Number(key.slice(4))];state.pinned=state.pinned.includes(v)?state.pinned.filter(x=>x!==v):[...state.pinned,v];render(true);return;}
    if(key==='extension')return sheet('Finder 扩展设置','<p>在 macOS 中，打开系统设置中的「Finder 扩展」并允许 FileMint。此处可预览两种状态。</p><label>扩展状态<select name="value">'+options(['已启用','待启用'],state.checks.ext?'已启用':'待启用')+'</select></label>','应用示例状态',data=>{state.checks.ext=data.get('value')==='已启用';});
    if(key==='home'||key==='root')return sheet(key==='home'?'授权个人目录':'授权磁盘根目录','<p>真实操作由系统目录选择器确认；本稿仅演示授权后的界面。</p>','确认示例授权',()=>{if(key==='home')state.catalog.access.push('~');else state.rootAccess=true;});
    if(key==='start-folder')return folderChoice('默认抽屉激活位置',['~/Documents','~/Downloads','~/Documents/设计项目'],v=>state.drawerStart=v);
    if(key.startsWith('remove-')){
      const [,category,idx]=key.split('-');const label=state.catalog[category][idx];
      return sheet('移除「'+label+'」', '<p>'+esc(category==='access'?'将撤销这里保存的目录授权。':'将此项目从当前列表移除。磁盘文件会保留。')+'</p>','移除',()=>state.catalog[category].splice(Number(idx),1));
    }
    if(key.startsWith('add-')){
      const category=key.slice(4);
      const candidates={apps:['Safari','预览','文本编辑','音乐'],favorites:Object.keys(favoritePaths),folders:['/Volumes/工作盘','/Volumes/归档','~/Documents/样本'],access:['~/Documents/样本','~/Downloads','/Volumes/工作盘']};
      const list=candidates[category].filter(v=>!state.catalog[category].includes(v));
      if(!list.length)return FM.toast('示例项目均已加入列表');
      const label={apps:'添加 App',favorites:'添加收藏',folders:'添加菜单文件夹',access:'授权其他目录'}[category];
      return sheet(label,'<p>选择示例项目以预览添加后的状态。</p><label>项目<select name="item">'+options(list)+'</select></label>','确认',data=>state.catalog[category].push(data.get('item')));
    }
    if(key==='record')return sheet('快捷搜索全局快捷键','<label>示例快捷键<select name="shortcut">'+options(['⌃⌥K','⌃⇧K','⌥⇧F'],state.values.shortcut||'⌃⌥K')+'</select></label>','应用',data=>state.values.shortcut=data.get('shortcut'));
    if(key==='update'){
      state.update='正在检查示例版本…';render(true);
      setTimeout(()=>{state.update='示例检查完成，当前版本已是最新。';if(state.page==='about')render(true);},650);return;
    }
    if(key.startsWith('workflow-')){
      const mode=key.slice(9), isLauncher=state.page==='launchers';
      if(mode==='alfred'||mode==='text')return sheet(mode==='alfred'?'配置 Alfred':'保存工作流生成的文本',mode==='alfred'?'<p>在 Alfred 工作流中添加 Open URL，传入已配置的 FileMint 草稿链接，再运行工作流检查草稿。</p>':'<p>在快捷指令中添加 FileMint 的创建动作，将上一步的文本传入内容字段，再运行以检查草稿。</p>','完成',()=>{});
      return sheet(mode==='script'?'配置 Raycast 命令':'配置项目笔记',input('name','名称',state.script||'新建项目笔记')+'<label>模板<select name="template">'+options(state.templates.filter(t=>t.enabled&&!['docx','xlsx'].includes(t.ext)).map(t=>t.name),'项目简报')+'</select></label><label>目标文件夹<select>'+options(state.catalog.favorites)+'</select></label>',isLauncher?'预览命令配置':'预览快捷指令配置',data=>{state.handoff[isLauncher?'launcher':'shortcut']=data.get('name');if(isLauncher)state.script=data.get('name');FM.toast('示例「'+data.get('name')+'」已配置');});
    }
  }
  const colors={'薄荷绿':'#39745b','海洋蓝':'#285e9d','柔和紫':'#694898','琥珀色':'#93521e','青色':'#087d86','靛蓝':'#4654ac','苔绿':'#5d721c','珊瑚色':'#bd503c','玫瑰色':'#ad3d74','岩灰':'#536b83'};
  function chooseValue(key,value) {
    const t=selectedTemplate();
    if(key==='page')return nav(allPages.find(p=>p[1]===value)[0]);
    if(key==='favoriteFilter'){state.favoritesFilter=value;render(true);return;}
    if(key==='filter'){
      state.filter=value;
      if(!filterTemplates().includes(t))state.selected=filterTemplates()[0]?.id;
    } else if(key==='placement'&&t)t.placement=value;
    else if(key==='accent'&&value==='自定义…'){
      render(true);
      return sheet('自定义强调色','<label>颜色<input type="color" name="color" value="'+esc(colors[state.values.accent]||state.values.customAccent||'#39745b')+'"></label>','应用',data=>{state.values.accent='自定义…';state.values.customAccent=data.get('color');FM.setAccent(data.get('color'));});
    } else {
      state.values[key]=value;
      if(key==='theme')FM.setTheme({'跟随系统':'system','浅色':'light','深色':'dark'}[value]);
      if(key==='accent')FM.setAccent(colors[value]);
    }
    render(true);
  }
  function bind() {
    mount.onclick=e=>{
      const el=e.target.closest('button');
      if(!el||el.disabled)return;
      if(el.hasAttribute('data-s-nav')){nav(el.dataset.sNav);mount.querySelector('.fs-nav-item[aria-current]')?.focus({preventScroll:true});return;}
      if(el.hasAttribute('data-s-action'))return runAction(el.dataset.sAction);
      if(el.hasAttribute('data-s-template')){
        const id=el.dataset.sTemplate;
        if(state.selected===id)return;
        state.selected=id;mount.querySelectorAll('[data-s-template]').forEach(b=>b.setAttribute('aria-pressed', String(b===el)));
        const inspectorPane=mount.querySelector('.fs-inspector');if(inspectorPane)inspectorPane.outerHTML=inspector(selectedTemplate());return;
      }
      if(el.hasAttribute('data-s-position')){state.values.position=el.dataset.sPosition;render(true);return;}
      if(el.hasAttribute('data-s-check')){
        const key=el.dataset.sCheck, was=el.getAttribute('aria-checked')==='true';
        if(key==='template'&&selectedTemplate())selectedTemplate().enabled=!was;else state.checks[key]=!was;
        if(state.page==='types'&&!filterTemplates().includes(selectedTemplate()))state.selected=filterTemplates()[0]?.id;
        render(true);mount.querySelector('[data-s-check="'+key+'"]')?.focus({preventScroll:true});
      }
    };
    mount.ondblclick=e=>{if(e.target.closest('[data-s-template]'))editTemplate('edit');};
    mount.onchange=e=>{if(e.target.matches('[data-s-choose]'))chooseValue(e.target.dataset.sChoose,e.target.value);};
    mount.oninput=e=>{if(e.target.matches('[data-s-query]')){const caret=e.target.selectionStart;state.searchFavorites=e.target.value;render(true);const field=mount.querySelector('[data-s-query]');field.focus();field.setSelectionRange(caret,caret);}};
    mount.onkeydown=e=>{
      if(!['ArrowDown','ArrowUp','Home','End'].includes(e.key))return;
      const from=e.target.closest('[data-s-template],.fs-nav-item');
      if(!from)return;
      e.preventDefault();
      const template=from.hasAttribute('data-s-template');
      const keys=template?filterTemplates().map(t=>t.id):allPages.map(p=>p[0]);
      const i=keys.indexOf(template?state.selected:state.page);
      const next=e.key==='Home'?0:e.key==='End'?keys.length-1:Math.max(0,Math.min(keys.length-1,i+(e.key==='ArrowDown'?1:-1)));
      if(template){state.selected=keys[next];render(true);}else nav(keys[next]);
      const active=mount.querySelector(template?'[data-s-template][aria-pressed="true"]':'.fs-nav-item[aria-current]');
      active?.focus({preventScroll:true});active?.scrollIntoView({block:'nearest'});
    };
  }
  document.addEventListener('fmthemechange',e=>{state.values.theme=({system:'跟随系统',light:'浅色',dark:'深色'})[e.detail]||'跟随系统';const picker=mount?.querySelector('[data-s-choose=theme]');if(picker)picker.value=state.values.theme;});
  window.FMViews=window.FMViews||{};
  window.FMViews.drawerSettings=()=>({position:state.values.position,hints:state.checks.hints});
  window.FMViews.savedFavorites=favoritesSnapshot;
  window.FMViews.enabledTemplates=()=>state.templates.filter(t=>t.enabled).map(t=>({...t}));
  window.FMViews.openSettings=id=>{state.page=allPages.some(p=>p[0]===id)?id:'types';FM.go('settings');if(mount?.isConnected)render();};
  window.FMViews.settings=host=>{
    mount=document.createElement('div');mount.className='fs-window';host.replaceChildren(mount);render();bind();
  };
})();
