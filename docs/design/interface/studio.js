(() => {
  const scenes = {
    settings:['设置','sliders','file-types-zh.jpg','模板与类型','现有实现让添加、导入和导出占一行，编辑、复制、预览与移除又占一行。','提案把作用于单个模板的动作移到检查器。切换模板时，示例内容、扩展名和可用操作一起变化。'],
    drawer:['文件抽屉','drawer','file-drawer-browse-zh.png','文件抽屉','路径、位置图标、导航和操作按钮大量使用相同的绿色。文件名需要和多行工具竞争注意力。','让当前位置和文件列表成为阅读起点。把选择后才有意义的动作集中到操作面板。'],
    search:['快速搜索','search','quick-search-zh.jpg','快速搜索','已有搜索框、分类、结果和底栏，键盘路径清楚。结果图标的底色和当前行的底色十分接近。','保留搜索框的主导地位。用图标、结果类别和明确的选中态，帮助人在按回车前确认下一步。'],
    create:['新建文件','file-plus','create-panel-zh.jpg','新建文件','文件名、格式、目录和编辑器连续铺开。长路径和说明占用用户下一步要输入的区域。','先命名，再确认目的地。模板决定内容区的形态，提交和取消始终留在同一处。'],
    finder:['Finder 菜单','finder','finder-create-menu-zh.jpg','Finder 菜单','系统菜单已经具备清楚的选中、展开和键盘行为，FileMint 能控制的是条目、分组、图标和配置。','保留原生菜单。用分隔线和具体动词区分开始新任务、套用模板、作用于当前选区。'],
    rename:['批量重命名','rename','batch-rename-zh.jpg','批量重命名','旧名和新名已有并排预览，长状态提示占据表格上方。每行都在重复同一种正常状态。','让新旧名称差异占据视线中心。冲突指向具体行，执行按钮包含影响项目数。'],
    info:['文件信息','info','file-info-zh.jpg','文件信息','摘要、算法说明、校验值和动作沿同一列展开。不同阶段都需要用户重新定位结果。','先读文件身份和元数据，再按需计算。让可复制的值和比较结果紧邻，状态变化有固定落点。'],
    resource:['资源工具','image','resource-panel-longmao-zh.png','资源工具','现有处理窗口已分开参数、预览和提交。继续优化的地方是不同任务切换时，用户视线能否停在同一处。','让图像占据主要面积，参数留在检查器，执行动作固定在底部。OCR 把可编辑文字作为输出对象。']
  };
  const icon=window.FMSymbol;
  const esc=(s)=>String(s ?? '').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
  const $=s=>document.querySelector(s);
  const systemAppearance=window.matchMedia('(prefers-color-scheme: dark)');
  const themeNames={system:['跟随系统','system'],light:['浅色','sun'],dark:['深色','moon']};
  let theme='system',accent='',route='',mode='',feedbackTimer;
  window.FMViews={};
  // Match the native palette policy, using the study's surface colors.
  function accentPalette(hex,dark) {
    const rgb=hex.slice(1).match(/../g).map(v=>parseInt(v,16));
    const mix=(from,to,amount)=>from.map((v,i)=>Math.round(v+(to[i]-v)*amount));
    const css=rgb=>'rgb('+rgb.join(',')+')';
    const luminance=rgb=>rgb.map(v=>v/255).map(v=>v<=.04045?v/12.92:((v+.055)/1.055)**2.4)
      .reduce((sum,v,i)=>sum+v*[.2126,.7152,.0722][i],0);
    const target=dark?[255,255,255]:[0,0,0];
    const selected=mix(dark?[41,46,42]:[255,254,250],rgb,dark?.24:.14);
    const surfaces=[luminance(dark?[52,61,54]:[233,237,230]),luminance(selected)];
    const background=dark?Math.max(...surfaces):Math.min(...surfaces);
    let adjusted=rgb;
    for(let step=0;step<=20;step++) {
      adjusted=mix(rgb,target,step/20);
      const light=luminance(adjusted);
      if((Math.max(light,background)+.05)/(Math.min(light,background)+.05)>=4.5)break;
    }
    return {'--accent':css(adjusted),'--selected':css(selected),'--accent-ink':css(mix(adjusted,target,.2)),'--on-accent':dark?'#171717':'#ffffff'};
  }
  function setTheme(value) {
    if (!Object.hasOwn(themeNames,value)) return;
    theme=value;
    document.documentElement.dataset.theme=value==='system'?(systemAppearance.matches?'dark':'light'):value;
    document.documentElement.dataset.themeChoice=theme;
    document.querySelectorAll('[data-choice]').forEach(b=>b.setAttribute('aria-pressed',String(b.dataset.choice===theme)));
    const root=document.documentElement.style;
    ['--accent','--accent-ink','--selected','--on-accent'].forEach(k=>root.removeProperty(k));
    if (accent) {
      const dark=document.documentElement.dataset.theme==='dark';
      Object.entries(accentPalette(accent,dark)).forEach(([key,value])=>root.setProperty(key,value));
    }
    document.dispatchEvent(new CustomEvent('fmthemechange',{detail:theme}));
  }
  function doc(ext,size=36) {
    const label=String(ext||'FILE').replace(/^\./,'').toUpperCase().slice(0,5);
    const colors=[
      [['MD','MARKD','TXT','PAGES'],'#397560','#d6e8da'],
      [['JS','JSON','YAML','CSV','HTML'],'#91662c','#f3e4c9'],
      [['PDF','DOCX','DOC'],'#9e5248','#f1d5ce'],
      [['PNG','JPG','JPEG','HEIC','WEBP'],'#696296','#e2dbed'],
      [['SWIFT','CSS','TS','PY'],'#3b6c91','#d3e5ef']
    ];
    const [,paper,tint]=colors.find(a=>a[0].includes(label))||[null,'#60717c','#dee4e8'];
    return '<span class="fm-paper" aria-hidden="true" style="--size:'+Number(size)+'px;--paper:'+paper+';--tint:'+tint+'"><b>'+esc(label)+'</b></span>';
  }
  function dialog(title,html,bind) {
    const sheet=$('#sheet');
    if(sheet.open)sheet.close();
    $('#sheet-title').textContent=title;
    $('#sheet-body').innerHTML=html;
    sheet.setAttribute('closedby','closerequest');
    const firstControl=$('#sheet-body').querySelector('input:not([disabled]), textarea:not([disabled]), select:not([disabled]), button:not([disabled])');
    if(firstControl)firstControl.autofocus=true;
    sheet.showModal();
    if (bind) bind(sheet);
    return sheet;
  }
  function toast(message) {
    clearTimeout(feedbackTimer);
    $('#feedback').textContent=message;
    feedbackTimer=setTimeout(()=>{$('#feedback').textContent='';},2600);
  }
  function beforePage(host) {
    const [, , file, title, issue, change]=scenes[route];
    host.innerHTML='<article class="review-page"><h1>'+title+'</h1><p>仓库中留存的中文实机截图 · 不同截图对应不同版本</p><img class="review-capture" title="原始素材 · '+file+'" src="images/reference/'+route+'.jpg" alt="FileMint 原有'+title+'界面"><div class="review-details"><div><h2>读图与调整</h2><p>'+issue+' '+change+'</p></div><button class="review-action">看交互原型 →</button></div></article>';
    host.querySelector('button').onclick=()=>show(route,'prototype');
  }
  const stateStudies = [
    ['首次启用','设置 / Finder 与文件夹','finder','启用 Finder 扩展','在系统设置中打开 FileMint 的 Finder 扩展，即可从 Finder 菜单开始新建文件。','打开扩展设置…','只在用户点击后打开系统设置。返回时读取真实状态，已启用便收起引导。'],
    ['目录授权','文件抽屉 / 打开目录','folder','允许访问「交付文件」','要查看此位置，请在系统目录选择器中选择「交付文件」。','取消 · 选择文件夹…','取消或选错目录时，保留抽屉原位置、选择和浏览上下文。'],
    ['移动中断','Finder / 移动到这里','folder','还有 1 个项目待移动','目标位置已存在同名的「封面.png」。已完成的 2 个项目保留在目标目录。','完成','保留未完成的移动。用户处理冲突后，可从目标目录的 Finder 菜单继续。'],
    ['拷贝失败','Finder / 拷贝文件内容','copy','文件超过 8 MiB','这次无法拷贝完整文本，剪贴板保留原内容。','关闭','小任务成功时用短反馈。失败时给出具体原因，长任务在原处提供取消。'],
    ['恢复受阻','文件工具 / 批量重命名','alert','有 1 个项目仍需恢复','原位置的名称已被占用。保留暂存文件，待处理后恢复操作前名称。','恢复操作前名称 · 导出恢复证据并解除阻塞…','恢复入口留在模块开关之外。导出并解除阻塞需要单独说明后果、勾选确认，默认聚焦取消。'],
    ['可用更新','关于 / 更新','download','有可用更新','紧接应用身份显示可用版本、对应发行摘要及完整说明。后台检查保持安静，下载由用户启动。','查看发行说明 · 更新并重新启动','下载阶段显示真实进度并允许取消。开始安装后移除取消入口，重启遵守进行中任务的约束。'],
    ['更改默认应用','Finder / 当前文件类型','app','为 PNG 图像更改默认应用','固定显示文件类型和当前账户范围。在兼容 App 中标记当前默认项，替换项使用明确的动作。','其他 App… · 设为默认','一次性打开使用“打开”。更改整个类型的关联使用“设为默认”，成功后回到 Finder。'],
    ['隐藏项目权限','文件工具 / Finder 文件可见性','eye','允许向 Finder 发送快捷键','切换隐藏项目需要 macOS 授权。按系统版本显示相应的设置路径，用户可以返回 Finder 手动按 Command-Shift-Period。','取消 · 打开系统设置…','仅在用户明确选择此操作且缺少权限时提示。返回后由用户再次发起操作。']
  ];
  function addStateStudies(page) {
    const wrap=document.createElement('section');
    wrap.className='study-section';
    wrap.innerHTML='<div class="study-heading"><h2>系统交接与异常状态</h2><label>查看样张 <select aria-label="选择交互状态"></select></label></div><div class="study-spec" aria-live="polite"></div>';
    page.querySelector('.review-details').before(wrap);
    const select=wrap.querySelector('select');
    stateStudies.forEach(([label],i)=>select.add(new Option(label,String(i))));
    const draw=()=>{
      const [,surface,symbol,title,body,actions,note]=stateStudies[Number(select.value)];
      wrap.querySelector('.study-spec').innerHTML='<div class="study-sample"><div class="study-context">'+esc(surface)+'</div><div class="study-title">'+icon(symbol,20)+'<strong>'+esc(title)+'</strong></div><p>'+esc(body)+'</p><div class="study-labels">'+esc(actions)+'</div></div><div class="study-note"><strong>行为说明</strong><p>'+esc(note)+'</p></div>';
    };
    select.onchange=draw;
    draw();
  }
  function guidePage(host) {
    const sample=(variable,label)=>'<span class="review-swatch"><i style="background:var('+variable+')"></i>'+label+'</span>';
    host.innerHTML='<article class="review-page"><h1>界面规范</h1><p class="review-lead">设置里看选项，抽屉里找文件，工具里看结果。每个窗口优先呈现手上正在处理的对象。</p><div class="review-fields">'+
      '<section><h2>材质与强调色</h2><p>浅色使用暖瓷白，深色使用石墨。窗口投影表达前后关系，页内用间距和细分隔线区分内容。</p><div class="review-samples">'+sample('--surface','内容')+sample('--sidebar','侧栏')+sample('--selected','选中')+sample('--accent','强调')+'</div></section>'+
      '<section><h2>字号与间距</h2><p>系统字体。标题 22–26 pt，正文 13 pt，辅助信息 11–12 pt。控件内距 4 或 8 pt，相关项间距 12 pt，区域间距 20 或 24 pt。文件扩展名和校验值使用等宽字。</p></section>'+
      '<section><h2>选择与焦点</h2><p>悬停用中性底色，选中用浅薄荷底和文字，键盘焦点用可见外环。错误带图标、具体原因和解决动作。</p><div class="review-samples"><span class="demo-row hover">悬停</span><span class="demo-row">✓ 选中</span><span class="demo-row focus">键盘焦点</span></div></section>'+
      '<section><h2>文件识别</h2><p>扩展名和纸页轮廓帮助快速扫读，图片处理保留真实缩略图。接入 macOS 时沿用文件、文件夹与应用自身的系统图标。</p><div class="review-samples">'+['MD','PDF','JSON','JPG','SWIFT'].map(s=>doc(s,32)).join('')+'</div></section>'+
      '<section><h2>提交与撤销</h2><p>新建窗口首次聚焦文件名。批量操作在预览后显示目标数量，冲突修正前保持提交禁用。危险确认优先聚焦取消。</p><div class="review-samples"><kbd>⌘</kbd><kbd>↩</kbd><span>确认已预览的重命名</span></div></section>'+
      '<section><h2>原生适配</h2><p>设置首选 1040 × 720 pt。小窗口让列表或检查器独立滚动，保留底部动作。减少透明度时回退实色，减少动态效果时直接切换。Finder 菜单与授权面板交由系统绘制。</p></section></div>'+
      '<div class="review-details"><div><h2>参考取舍</h2><p>从 Things 借鉴列表的阅读节奏，从 Alfred 借鉴键盘选中与执行，从 Pixelmator Pro 借鉴画布和检查器的主次。</p><div class="review-references"><a href="https://culturedcode.com/things/" target="_blank" rel="noopener">Things ↗</a><a href="https://www.alfredapp.com/" target="_blank" rel="noopener">Alfred ↗</a><a href="https://www.apple.com/pixelmator-pro/" target="_blank" rel="noopener">Pixelmator Pro ↗</a></div></div></div></article>';
    addStateStudies(host.querySelector('.review-page'));
  }
  function render() {
    const sheet=$('#sheet');
    if(sheet.open)sheet.close();
    const old=$('#scene'),host=document.createElement('div');
    old.dispatchEvent(new Event('fmleave'));
    host.id='scene';
    old.replaceWith(host);
    $('#feedback').textContent='';
    $('#desktop').classList.toggle('review',mode!=='prototype');
    $('#desktop').scrollTop=0;
    document.querySelectorAll('[data-mode],[data-scene]').forEach(b=>{
      const active=b.dataset.mode===mode||b.dataset.scene===route;
      if(active)b.setAttribute('aria-current','page');else b.removeAttribute('aria-current');
    });
    $('#scenes').hidden=mode==='guide';
    $('.studio-footer').hidden=mode==='guide';
    document.body.dataset.mode=mode;
    if(mode==='guide')guidePage(host);
    else if(mode==='before')beforePage(host);
    else window.FMViews[route](host);
    document.title=(mode==='guide'?'设计规范':scenes[route][0])+' · FileMint 交互设计稿';
  }
  function readAddress() {
    const [requested,review]=location.hash.slice(1).split('/');
    const selected=Object.hasOwn(scenes,requested)?requested:'settings';
    const selectedMode=['before','guide'].includes(review)?review:'prototype';
    if(route===selected && mode===selectedMode) return;
    route=selected;
    mode=selectedMode;
    render();
  }
  function show(nextRoute,nextMode='prototype') {
    if(!Object.hasOwn(scenes,nextRoute))return;
    const hash='#'+nextRoute+(nextMode==='prototype'?'':'/'+nextMode);
    if(location.hash!==hash)location.hash=hash;
    route=nextRoute;
    mode=nextMode;
    render();
  }
  window.FM={
    icon,doc,esc,dialog,go:show,toast,setTheme,
    get theme(){return theme;},
    setAccent:(color)=>{accent=/^#[\da-f]{6}$/i.test(color)&&color.toLowerCase()!=='#3a8067'?color:'';setTheme(theme);},
    closeDialog:()=>{if($('#sheet').open)$('#sheet').close();},
    traffic:()=>'<span class="fm-traffic" aria-hidden="true"><i></i><i></i><i></i></span>'
  };
  document.addEventListener('DOMContentLoaded',()=>{
    $('#scenes').innerHTML=Object.entries(scenes).map(([key,[title,symbol]])=>'<button data-scene="'+key+'">'+icon(symbol,16)+'<span>'+title+'</span></button>').join('');
    $('.studio-themes').innerHTML=Object.entries(themeNames).map(([key,[title,symbol]])=>'<button data-choice="'+key+'" aria-label="'+title+'" title="'+title+'">'+icon(symbol,16)+'</button>').join('');
    $('.studio-close').innerHTML=icon('x',13);
    $('.studio-close').onclick=window.FM.closeDialog;
    $('.studio-modes').onclick=e=>{const b=e.target.closest('[data-mode]');if(b)show(route,b.dataset.mode);};
    $('.studio-themes').onclick=e=>{const b=e.target.closest('[data-choice]');if(b)setTheme(b.dataset.choice);};
    $('#scenes').onclick=e=>{const b=e.target.closest('[data-scene]');if(b)show(b.dataset.scene,mode==='guide'?'prototype':mode);};
    window.addEventListener('hashchange',readAddress);
    systemAppearance.addEventListener('change',()=>{if(theme==='system')setTheme('system');});
    setTheme(theme);
    readAddress();
  });
})();
