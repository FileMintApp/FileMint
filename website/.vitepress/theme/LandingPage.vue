<script setup lang="ts">
import { computed, nextTick, onMounted, ref } from 'vue'
import { withBase } from 'vitepress'
import AppIcon from './FileDrawDemoIcon.vue'
import LatestRelease from './LatestRelease.vue'
import { LATEST_RELEASE_URL } from './release.mjs'

const props = withDefaults(defineProps<{ lang?: 'zh' | 'en' }>(), { lang: 'zh' })
const t = (zh: string, en: string) => props.lang === 'en' ? en : zh
const page = (name: string) => withBase(`${t('', '/en')}/${name}.html`)
const guide = (zh: string, en: string) => `${page('guide')}#${t(zh, en)}`
const drawerGuide = computed(() => guide('file-drawer', 'file-drawer'))
const drawerDemo = computed(() => page('filedraw-demo'))
const searchGuide = computed(() => guide('用快捷搜索找到操作、模板和设置', 'find-actions-templates-and-settings-with-quick-search'))

function capture(name: string, width: number, height: number, zh: string, en: string, format = 'webp') {
  return { src: withBase(`/images/current/${name}-${props.lang}.${format}`), alt: t(zh, en), width, height }
}
const workspaces = computed(() => ({
  drawer: {
    label: 'FileDraw', name: t('FileDraw 文件抽屉', 'FileDraw for macOS'), icon: 'drawer',
    text: t('从屏幕边缘打开项目文件夹。输入「海岸 ext:jpg」筛选照片，按空格预览，或把不同文件夹里的素材收集起来，排好顺序一起拖出。', 'Open a project folder at the edge of your screen. Type “coast ext:jpg” to filter photos and press Space to preview. Collect files across folders, sort them and drag them out together.'),
    photo: capture('drawer', 1312, 1136, 'FileDraw 的位置侧栏、当前目录和文件列表', 'FileDraw with its locations sidebar, current folder and file list'),
    link: drawerGuide.value
  },
  create: {
    label: t('新建文件', 'New File'), name: t('Finder · 新建文件', 'Finder · New File'), icon: 'plus',
    text: t('在 Finder 的文件夹空白处点右键，选「新建文件…」。填好文件名、格式和第一段内容，按 ⌘↩ 创建。', 'Right-click the background of a Finder folder and choose New File…. Set the name and format, write the first few lines, then press ⌘↩ to create.'),
    photo: capture('create', 1160, 1108, '新建文件面板中的名称、格式、保存位置与内容编辑区', 'The New File panel with name, format, destination and starter content'),
    link: page('new-file')
  },
  templates: {
    label: t('模板库', 'Templates'), name: t('模板与类型', 'Templates & Types'), icon: 'file',
    text: t('把常用的 Markdown 开头存成模板，或导入一份 Word、Excel 文档。下次从 Finder 就能在当前目录创建独立副本。', 'Save the opening of a Markdown brief, or import a Word or Excel document. Next time, create a fresh copy in the folder where you’re working.'),
    photo: capture('templates', 2080, 1440, '模板与类型窗口中的模板库、所选模板和检查器', 'The template library with its selected template and inspector'),
    link: guide('保存常用模板', 'save-reusable-templates')
  },
  images: {
    label: t('图片工具', 'Images'), name: t('资源工具 · 调整尺寸', 'Resource Tools · Resize Image'), icon: 'image',
    text: t('一次导出多个尺寸，或在压缩时为每张 JPEG 设置大小上限。把常用参数存成预设，下次选好图片就能用。原图保留。', 'Export several sizes at once or set a KB limit for each JPEG in Compress Image. Save your settings as a preset for the next batch. Your originals stay intact.'),
    photo: capture('resource', 1800, 1315, '调整图片尺寸窗口中的海岸照片预览、尺寸参数与输出位置', 'Resize Image with a coastal photograph, size controls and output destination'),
    link: guide('处理图片与提取文字', 'process-images-and-extract-text')
  },
  apps: {
    label: t('使用 App 打开', 'Open with'), name: t('Finder · 使用 App 打开', 'Finder · Open with App'), icon: 'grid',
    text: t('添加你常用的编辑器或终端，选择它在 Finder 菜单中的位置。下次从当前文件夹或选中的项目直接打开。', 'Add your editor or terminal and choose where it appears in the Finder menu. Open the current folder or selected items in that app.'),
    photo: capture('open-with', 1800, 1246, '使用 App 打开设置，可添加自己的应用并安排菜单位置', 'Open with App settings for adding your own apps and choosing menu placement'),
    link: guide('用自己的-app-打开项目或当前文件夹', 'open-selected-items-or-the-current-folder-with-your-apps')
  },
  search: {
    label: t('快捷搜索', 'Quick Search'), name: t('快捷搜索', 'Quick Search'), icon: 'search',
    text: t('搜索新建操作、图片工具、已启用的模板、常用位置和设置。在「通用」开启可自定义的 ⌃⌥K 后，从其他 App 也能唤出搜索。', 'Find a creation action, image tool, enabled template, favorite or setting. Enable the customizable ⌃⌥K shortcut in General to open search from another app.'),
    photo: capture('search', 1360, 1000, '快捷搜索的输入框、类别和结果列表', 'Quick Search with its search field, categories and results'),
    link: searchGuide.value
  }
}))
const scenes = computed(() => Object.values(workspaces.value))
const active = ref(0)
const scene = computed(() => scenes.value[active.value])
const tabs = ref<HTMLDivElement>()
function onTabKey(event: KeyboardEvent, index: number) {
  const last = scenes.value.length - 1
  let next: number
  switch (event.key) {
    case 'ArrowRight': next = index === last ? 0 : index + 1; break
    case 'ArrowLeft': next = index === 0 ? last : index - 1; break
    case 'Home': next = 0; break
    case 'End': next = last; break
    default: return
  }
  event.preventDefault()
  active.value = next
  tabs.value?.querySelectorAll('button')[next]?.focus()
}

type Photo = ReturnType<typeof capture>
const dialog = ref<HTMLDialogElement>()
const enlarged = ref<Photo>()
async function enlarge(photo: Photo) {
  enlarged.value = photo
  await nextTick()
  dialog.value?.showModal()
}
const drawerViews = computed(() => [
  { title: t('按名称筛选文件', 'Filter the open folder'), photo: capture('drawer-search', 1312, 1136, '文件抽屉按输入的名称筛选当前文件夹', 'FileDraw filtering the open folder by name') },
  { title: t('查看选中项的操作', 'See actions for a selection'), photo: capture('drawer-actions', 1312, 1136, '文件抽屉为当前选区打开操作面板', 'The action palette open for a selected item in FileDraw') }
])
const tools = computed(() => [
  {
    title: t('批量重命名', 'Batch Rename'), link: guide('批量重命名', 'batch-rename'),
    photo: capture('rename', 1800, 1279, '批量重命名窗口并排显示原名和预览的新名称', 'Batch Rename showing original and proposed names side by side'),
    text: t('从开头或末尾移除旧编号，再统一编号。逐行核对新旧名称，保留扩展名。遇到冲突会停止，最近一次成功的批量改名可以撤销。', 'Strip old numbers from either end of each name, then renumber the batch. Review names side by side. Extensions stay protected, conflicts block the rename and you can undo the last successful batch.'),
    scope: t('本地可写 APFS · 2–1,000 个项目', 'Local writable APFS · 2–1,000 items')
  },
  {
    title: t('文件信息与校验值', 'File Info & checksums'), link: guide('文件信息与校验值', 'file-info-and-checksums'),
    photo: capture('info', 1200, 1184, '文件信息窗口中的文件属性和校验值控件', 'File Info showing file properties and checksum controls'),
    text: t('先查看一个文件的大小、类型和日期。需要核对下载时，再计算 SHA-256 等校验值，拷贝结果，或粘贴预期值进行比对。', 'Check a file’s size, kind and dates. When you need to verify a download, calculate a checksum such as SHA-256. Copy the result or paste the expected value to compare.'),
    scope: t('单个普通文件 · 四种校验算法', 'One regular file · Four checksum algorithms')
  }
])
const actions = computed(() => [
  { icon: 'file', title: t('新建与模板', 'Creation & templates'), text: t('从文本或 Office 模板开始，也能把剪贴板里的文字存成文件，或把截图存成 PNG、JPEG。', 'Start with a text or Office template, save copied text to a file or turn a screenshot into a PNG or JPEG.'), link: workspaces.value.create.link },
  { icon: 'copy', title: t('拷贝文件内容', 'Copy File Contents'), text: t('按需开启后，右键即可拷贝完整的受支持文本。源文件与解码后的文本各限 8 MiB。', 'Enable this tool to copy a supported text file from Finder. The source and decoded text are each limited to 8 MiB.'), link: guide('拷贝文件内容', 'copy-file-contents') },
  { id: 'resources', icon: 'image', title: t('图片与 OCR', 'Images & OCR'), text: t('转换、压缩、缩放、生成图标、拼接、识别文字，或清理隐私元数据。', 'Convert, compress, resize, generate icons, stitch, recognize text or remove private metadata.'), link: workspaces.value.images.link },
  { icon: 'star', title: t('常用位置', 'Favorite Locations'), text: t('收藏项目文件夹或常用文件，在 Finder 或快捷搜索中再次找到它们。', 'Save project folders and frequently used files, then find them from Finder or Quick Search.'), link: guide('保存和查找常用文件-夹', 'save-and-find-favorite-locations') },
  { icon: 'grid', title: t('使用 App 打开', 'Open with App'), text: t('把常用编辑器和终端加进 Finder 菜单。应用列表和菜单位置由你配置。', 'Put the editors and terminals you use in Finder. Choose the apps and their menu positions.'), link: workspaces.value.apps.link },
  { icon: 'sliders', title: t('外观与菜单', 'Appearance & menus'), text: t('选择浅色、深色或跟随系统，再调整强调色与 Finder 菜单图标。', 'Choose light, dark or system appearance, then set the accent color and Finder menu icons.'), link: guide('调整外观与更新', 'appearance-and-updates') }
])
const questions = computed(() => [
  [t('支持哪些 Mac？', 'Which Macs are supported?'), t('当前稳定版支持 macOS 13 或更新系统的 M 系列 Mac。Intel 机型请参阅安装指南中的历史版本说明。', 'The stable app supports M-series Macs running macOS 13 or later. The installation guide covers historical Intel builds.')],
  [t('怎样在 Finder 看见菜单？', 'How do I enable the Finder menu?'), t('在系统设置中启用 FileMint 的 Finder 扩展，再检查当前文件夹是否在菜单显示范围内。操作文件需要相应的访问授权。', 'Enable the FileMint Finder extension in System Settings and include the folder in the configured menu scope. Grant access when a file operation needs it.')],
  [t('FileMint 怎样收费？', 'How is FileMint licensed?'), t('个人、教育、研究及其他非商业用途免费。商业使用须事先取得书面授权，或单独购买商业许可。', 'Personal, educational, research and other non-commercial use is free. Commercial use requires prior written authorization or a separate commercial license.')]
])
const rulePhoto = computed(() => capture('filename-rule', props.lang === 'zh' ? 940 : 1360, 1138,
  '开发版模板编辑器中的文件名变量、项目输入与预览', 'Development build showing the filename editor, project field and preview', 'png'))
const libraryPhoto = computed(() => capture('library', props.lang === 'zh' ? 2080 : 1920, props.lang === 'zh' ? 1440 : 1360,
  '开发版模板库中的分组筛选、置顶的项目简报和项目目录入口',
  'Development library with group filters, a pinned Project Brief and the Project Folders button', 'png'))
const command = 'brew install --cask filemintapp/tap/filemint'
const copyResult = ref('')
async function copyCommand() {
  try {
    await navigator.clipboard.writeText(command)
    copyResult.value = t('已拷贝', 'Copied')
  } catch {
    copyResult.value = t('请选中命令并手动拷贝', 'Select and copy the command manually')
  }
}

const portrait = ref(false)
onMounted(() => {
  // Pick one cut per visit so rotating the phone won't restart playback.
  portrait.value = window.matchMedia('(max-width: 560px) and (orientation: portrait)').matches
})

const shortPlayer = ref<HTMLVideoElement>()
const shortOpen = ref(false)
const shortName = computed(() => `coast${portrait.value ? '-portrait' : ''}-${props.lang}`)
const shortPoster = computed(() => withBase(`/images/current/${shortName.value}.webp`))
const shortSource = computed(() => withBase(`/videos/${shortName.value}.mp4`))

async function playShort() {
  shortOpen.value = true
  await nextTick()
  const player = shortPlayer.value
  if (!player) return
  player.focus({ preventScroll: true })
  player.scrollIntoView({ block: 'nearest' })
  // Leave native controls in place if the browser requires another gesture.
  await player.play().catch(() => {})
}

const filmName = computed(() => portrait.value ? 'filemint-film-portrait' : 'filemint-film')
const filmSource = computed(() => withBase(`/videos/${filmName.value}-zh.mp4`))
const filmPoster = computed(() => withBase(`/images/current/${filmName.value}-${props.lang}.webp`))
const drawerVideo = withBase('/videos/filedraw-walkthrough-en.mp4')
const drawerPoster = withBase('/images/current/walkthrough-poster.webp')
const productIcon = withBase('/apple-touch-icon.png')
</script>

<template>
  <main class="mint-home" :lang="lang">
    <dialog ref="dialog" class="capture-dialog" :aria-label="t('界面截图', 'Interface screenshot')"
      @click="($event.target === dialog) && dialog?.close()">
      <form method="dialog"><button autofocus>{{ t('关闭预览', 'Close preview') }} <span aria-hidden="true">×</span></button></form>
      <img v-if="enlarged" v-bind="enlarged">
    </dialog>

    <section class="masthead" :aria-label="t('探索工作区', 'Explore the workspaces')">
      <header class="hero-copy wrap">
        <div class="hero-art" aria-hidden="true">
          <img :src="withBase('/images/file-trail.svg')" width="560" height="132" alt="">
          <img class="hero-icon" :src="productIcon" :srcset="`${withBase('/web-app-manifest-512x512.png')} 2x`"
            width="116" height="116" alt="">
        </div>
        <p class="hero-product">FileMint</p>
        <h1>{{ t('给 Mac 添个', 'A file drawer ') }}<em>{{ t('文件抽屉', 'for your Mac.') }}
          <svg class="underline" viewBox="0 0 300 17" preserveAspectRatio="none" aria-hidden="true">
            <path d="M4 13Q104 -4 295 9Q301 11 295 13Q154 5 6 17Q0 17 4 13Z" fill="currentColor"/>
          </svg>
          <AppIcon name="pointer" />
        </em></h1>
        <p class="hero-description">{{ t('写稿时想找张图？拉开 FileDraw，按空格预览，拖进稿子。', 'Open FileDraw, preview a photo with Space and drag it into your draft.') }}
          <br>{{ t('还能在 Finder 里右键新建文档、批量改名、处理图片。', 'Right-click in Finder to create files, rename a batch or edit images.') }}</p>
        <div class="hero-actions">
          <a class="button-primary" :href="LATEST_RELEASE_URL"><AppIcon name="apple" />{{ t('下载 Mac 版', 'Download for Mac') }}</a>
          <a class="button-secondary hero-try" :href="drawerDemo"><AppIcon name="pointer" />{{ t('在线体验', 'Try online') }}</a>
        </div>
        <p class="hero-compat"><span>macOS 13+ · {{ t('M 系列 Mac', 'M-series Macs') }}</span> <LatestRelease :lang="lang" /></p>
      </header>

      <figure id="coast-shot" class="film coast-shot wrap">
        <button v-if="!shortOpen" class="show-coast" type="button" @click="playShort" aria-describedby="coast-description"
          :aria-label="t('播放《海边那张》，18 秒，有配乐', 'Play The Coast Shot, 18 seconds with music')">
          <img class="coast-bg" :src="withBase('/images/coast-1500.webp')" width="1500" height="938" alt="">
          <img class="coast-window" v-bind="workspaces.drawer.photo" alt="">
          <span class="coast-print"><img :src="withBase('/images/coast-720.webp')" width="720" height="450" alt=""></span>
          <img class="coast-paper" :src="withBase('/images/current/fold-search.png')" width="384" height="384" alt="">
          <span class="play-coast">
            <AppIcon name="play" />{{ t('海边那张', 'The Coast Shot') }}
            <span>{{ t('18 秒', '18s') }}</span>
          </span>
        </button>
        <video v-else ref="shortPlayer" controls playsinline preload="none" :src="shortSource"
          :poster="shortPoster" :class="{ portrait }"
          :width="portrait ? 1080 : 1920" :height="portrait ? 1920 : 1080"
          :aria-label="t('海边那张', 'The Coast Shot')" aria-describedby="coast-description">
          <track kind="captions" :srclang="lang" :label="t('简体中文', 'English')" :src="withBase('/videos/coast-' + lang + '.vtt')">
          <a :href="shortSource">{{ t('打开短片 MP4', 'Open short film MP4') }}</a>
        </video>
        <figcaption>
          <span id="coast-description">{{ t('有配乐 · 开发版与示例文件 · 拖放示意', 'Music · Development build · Sample files and simulated drag') }}</span>
          <span class="more-films">
            <a class="text-link" href="#file-drawer-demo">{{ t('抽屉实录 · 17 秒', 'Walkthrough · 17s') }}</a>
            <a class="text-link" href="#filemint-film">{{ t('产品全片 · 38 秒', 'Full film · 38s') }}</a>
          </span>
        </figcaption>
      </figure>

      <div ref="tabs" class="scene-tabs" role="tablist" :aria-label="t('切换工作区', 'Choose a workspace')">
        <button v-for="(item, i) in scenes" :id="`workspace-tab-${i}`" :key="item.label" type="button" role="tab"
          aria-controls="workspace-panel" :aria-selected="active === i" :tabindex="active === i ? 0 : -1"
          @click="active = i" @keydown="onTabKey($event, i)"><AppIcon :name="item.icon" />{{ item.label }}</button>
      </div>
      <div id="workspace-panel" role="tabpanel" :aria-labelledby="`workspace-tab-${active}`" tabindex="0" class="desktop-scene wrap">
        <button class="hero-window" type="button" @click="enlarge(scene.photo)" :aria-label="t('放大截图', 'Enlarge screenshot') + ' · ' + scene.label">
          <img class="coast" :src="withBase('/images/coast-1500.webp')"
            :srcset="`${withBase('/images/coast-720.webp')} 720w, ${withBase('/images/coast-1500.webp')} 1500w`"
            sizes="(min-width: 1200px) 1040px, 92vw" width="1500" height="938" alt="">
          <img class="scene-photo" :key="scene.photo.src" v-bind="scene.photo" :fetchpriority="active === 0 ? 'high' : undefined">
          <span><AppIcon name="expand" /></span>
        </button>
        <div class="scene-caption">
          <div>
            <h2>{{ scene.name }}</h2>
            <p>{{ scene.text }}</p>
          </div>
          <div>
            <a class="text-link" :href="scene.link">{{ t('使用指南', 'Read the guide') }} ↗</a>
            <p>{{ t('开发版实机截图 · 点击放大', 'Development build · Click to enlarge') }}</p>
          </div>
        </div>
      </div>
    </section>

    <div class="essentials"><ul class="wrap">
      <li><AppIcon name="desktop" />{{ t('原生 macOS 应用', 'Native to macOS') }}</li>
      <li><AppIcon name="drive" />{{ t('文件在本机处理', 'On-device processing') }}</li>
      <li><AppIcon name="check" />{{ t('无需账号', 'No account required') }}</li>
      <li><AppIcon name="star" />{{ t('非商业使用免费', 'Free for non-commercial use') }}</li>
    </ul></div>

    <section id="file-drawer" class="section-band wrap watch-grid">
      <figure id="file-drawer-demo" class="film">
        <video controls playsinline preload="none" loading="lazy" :poster="drawerPoster" width="1920" height="1080"
          aria-labelledby="film-name" aria-describedby="film-description">
          <source :src="drawerVideo" type="video/mp4">
          <a :href="drawerVideo">{{ t('打开 MP4', 'Open MP4') }}</a>
        </video>
        <figcaption><strong id="film-name">{{ t('FileDraw 操作实录', 'FileDraw in action') }}</strong>
          <span>{{ t('17 秒 · 开发版英文界面 · 无声', '17 seconds · Development build · English UI · Silent') }}</span></figcaption>
        <p id="film-description">{{ t('在 Coastal Journal 里筛选海岸照片，按空格预览，查看文件操作，再收起和重新打开抽屉。', 'Filter Coastal Journal by name, preview a photo with Space and explore its actions. Close and reopen the drawer.') }}</p>
      </figure>
      <div class="drawer-guide chapter-copy">
        <p class="overline"><AppIcon name="drawer" />FileDraw</p>
        <h2>{{ t('拉开抽屉，就地预览。', 'A folder that comes to you.') }}</h2>
        <p>{{ t('在「扩展功能 → 文件抽屉」中开启 FileDraw，授权一个文件夹。FileMint 运行时，按 ⌃⌥D 就能打开抽屉。此功能默认关闭。', 'FileDraw starts off. Enable it in Extensions → File Drawer and authorize a folder. Press ⌃⌥D to open it while FileMint is running.') }}</p>
        <dl class="key-list">
          <div><dt><kbd>⌘F</kbd></dt><dd>{{ t('筛选当前文件夹', 'Filter this folder') }}</dd></div>
          <div><dt><kbd>{{ t('空格', 'Space') }}</kbd></dt><dd>{{ t('快速查看文件', 'Preview with Quick Look') }}</dd></div>
          <div><dt><kbd>⌘K</kbd></dt><dd>{{ t('查看选中项操作', 'Open file actions') }}</dd></div>
        </dl>
        <div class="drawer-stills">
          <button v-for="item in drawerViews" :key="item.title" type="button" @click="enlarge(item.photo)">
            <img v-bind="item.photo" alt="" loading="lazy">
            <span>{{ item.title }} <AppIcon name="expand" /></span>
          </button>
        </div>
        <div class="drawer-links">
          <a class="text-link" :href="drawerDemo">{{ t('在线体验 FileDraw', 'Try FileDraw online') }} →</a>
          <a class="text-link" :href="drawerGuide">{{ t('查看设置指南', 'Setup guide') }} ↗</a>
        </div>
      </div>
    </section>

    <section id="quick-search" class="search-band">
      <div id="quick-actions" class="wrap search-layout">
        <div class="chapter-copy">
          <p class="overline"><AppIcon name="search" />{{ t('快捷搜索', 'Quick Search') }}</p>
          <h2>{{ t('下一份草稿，', 'A few keys') }}<br><em>{{ t('从键盘开始。', 'to a new draft.') }}</em></h2>
          <p>{{ t('输入模板名，用方向键选中结果，按回车进入草稿。要提取截图里的文字，输入 OCR，按回车选图即可。', 'Type a template name, select it with the arrow keys and press Return to open a draft. To extract text from a screenshot, type OCR and press Return to choose an image.') }}</p>
          <div class="keycaps" role="img" aria-label="Control + Option + K"><kbd>⌃</kbd><kbd>⌥</kbd><kbd>K</kbd></div>
          <p class="shortcut-note">{{ t('全局快捷键默认关闭，可在「通用」启用或更改。FileMint 运行时可用。', 'The global shortcut starts off. Enable or customize it in General. FileMint must be running.') }}</p>
          <a class="text-link" :href="searchGuide">{{ t('查看快捷搜索指南', 'Quick Search guide') }} ↗</a>
        </div>
        <button class="search-capture" type="button" @click="enlarge(workspaces.search.photo)" :aria-label="t('放大快捷搜索截图', 'Enlarge Quick Search screenshot')">
          <img v-bind="workspaces.search.photo" loading="lazy">
        </button>
      </div>
    </section>

    <section id="workflows" class="section-band wrap preview-story">
      <header id="development-preview" class="section-intro">
        <div><p class="overline"><AppIcon name="actions" />{{ t('常用操作', 'Workflows') }}</p>
          <h2 id="preview-heading">{{ t('收齐素材，', 'Gather your files.') }}<br><em>{{ t('整理好再交付。', 'Get them ready.') }}</em></h2>
        </div>
        <p>{{ t('从不同文件夹收集照片，统一编号，再导出适合网页的尺寸。选择一项查看步骤。', 'Collect photos from several folders, number them in order and export copies for the web. Choose a task for instructions.') }}</p>
      </header>
      <nav class="preview-links" aria-labelledby="preview-heading">
        <slot name="preview" />
      </nav>
    </section>

    <section id="filename-rules" class="section-band wrap filename-story">
      <button type="button" class="editor-shot" @click="enlarge(rulePhoto)" :aria-label="rulePhoto.alt">
        <img v-bind="rulePhoto" loading="lazy">
        <span>{{ t('开发版界面预览', 'Development build preview') }}</span>
      </button>
      <div class="chapter-copy">
        <p class="overline"><AppIcon name="file" />{{ t('文件名规则', 'Filename rules') }}</p>
        <h2>{{ t('新建一份简报，', 'Start with') }}<br><em>{{ t('文件名也填好了。', 'a better name.') }}</em></h2>
        <p>{{ t('在文本、Word 或 Excel 模板的文件名里插入项目名、日期或年份。创建时可以临时换项目，也可以直接改文件名。日期和年份使用 UTC。', 'Use the project name, date or year in a text, Word or Excel template’s filename. Change the project for one draft or type a different name. Dates and years use UTC.') }}</p>
        <div class="rule-output">
          <code v-pre>{{project}}-{{date}}.md</code>
          <span><AppIcon name="arrow" />{{ t('海岸手记', 'Coastal Journal') }}-2026-01-01.md</span>
        </div>
        <a class="text-link" :href="guide('filename-rules', 'filename-rules')">{{ t('了解文件名规则', 'Explore filename rules') }} ↗</a>
      </div>
    </section>

    <section id="roadmap" class="section-band wrap project-story" aria-labelledby="project-heading">
      <div class="chapter-copy">
        <p class="overline"><AppIcon name="folder" />{{ t('项目模板', 'Project templates') }}</p>
        <h2 id="project-heading">{{ t('项目目录，', 'New project,') }}<br><em>{{ t('一次建好。', 'familiar folders.') }}</em></h2>
        <p>{{ t('把常用的文件夹、简报和预算表存成一套结构。开启项目变量，填一次客户名和日期，就能预览整套路径和起始文本。', 'Save a folder structure with a brief and a budget sheet. Turn on project variables, enter the client and date once, then preview the paths and starter text together.') }}</p>
        <a class="text-link" :href="guide('project-folders', 'project-folders')">{{ t('查看项目目录示例', 'See a sample project') }} ↗</a>
      </div>
      <button class="library-shot" type="button" @click="enlarge(libraryPhoto)" :aria-label="t('放大模板库截图', 'Enlarge template library screenshot')">
        <img v-bind="libraryPhoto" loading="lazy">
      </button>
      <div class="roadmap-content">
        <slot />
        <nav :aria-label="t('创建指南', 'Creation guides')">
          <a class="text-link" :href="guide('template-library', 'template-library')">{{ t('整理模板库', 'Organize templates') }} ↗</a>
          <a class="text-link" :href="guide('first-file', 'first-file')">{{ t('首次创建', 'First file') }} ↗</a>
          <a class="text-link" :href="guide('creation-recovery', 'creation-recovery')">{{ t('恢复草稿', 'Recover a draft') }} ↗</a>
        </nav>
      </div>
    </section>

    <section id="file-tools" class="section-band wrap">
      <header class="section-intro"><div><p class="overline"><AppIcon name="desktop" />Finder</p><h2>{{ t('改名前有预览，', 'Review a batch.') }}<br><em>{{ t('下载后能核对。', 'Verify a file.') }}</em></h2></div>
        <p>{{ t('在「文件（夹）工具」中启用需要的操作。这两项默认关闭，可以分别添加到 Finder 菜单。', 'Enable the actions you need in File & Folder Tools. Both start off and can be added to Finder independently.') }}</p>
      </header>
      <div class="tool-pair">
        <article v-for="tool in tools" :key="tool.title">
          <button class="tool-capture" type="button" @click="enlarge(tool.photo)" :aria-label="t('放大截图', 'Enlarge screenshot') + ' · ' + tool.title">
            <img v-bind="tool.photo" loading="lazy">
          </button>
          <p class="tool-scope">{{ tool.scope }}</p>
          <h3><a :href="tool.link">{{ tool.title }} <span aria-hidden="true">↗</span></a></h3>
          <p>{{ tool.text }}</p>
        </article>
      </div>
    </section>

    <section id="features" class="section-band wrap directory">
      <div id="finder" class="chapter-copy"><p class="overline"><AppIcon name="grid" />FileMint</p><h2>{{ t('Finder 工具箱', 'The Finder toolkit') }}</h2>
        <a class="text-link" :href="page('guide')">{{ t('打开完整使用指南', 'Open the user guide') }} ↗</a>
      </div>
      <ul><li v-for="action in actions" :id="action.id" :key="action.title"><a :href="action.link">
        <AppIcon :name="action.icon" /><div><h3>{{ action.title }}</h3><p>{{ action.text }}</p></div><span aria-hidden="true">↗</span>
      </a></li></ul>
    </section>

    <figure id="filemint-film" class="film product-film wrap">
      <video controls playsinline preload="none" loading="lazy" :src="filmSource" :poster="filmPoster"
        :class="{ portrait }" :width="portrait ? 1080 : 1920" :height="portrait ? 1920 : 1080"
        aria-labelledby="product-film-title" aria-describedby="product-film-description">
        <track kind="subtitles" srclang="en" label="English" :default="lang === 'en'"
          :src="withBase('/videos/filemint-film-en.vtt')">
        <a :href="filmSource">{{ t('打开宣传片 MP4', 'Open the film as MP4') }}</a>
      </video>
      <figcaption>
        <strong id="product-film-title">{{ t('FileMint 宣传片《从新建到成稿》', 'FileMint · From First File to Final Draft') }}</strong>
        <span>{{ t('38 秒 · 中文画面 · 有配乐', '38s · Chinese visuals · English subtitles · Music') }}</span>
      </figcaption>
      <p id="product-film-description">{{ t('在 Finder 里右键新建简报，给照片批量编号，导出三种尺寸，再用快捷搜索和 FileDraw 把素材带进《海岸手记》。画面使用开发版界面和示例文件。', 'Start a brief in Finder, number photos in a batch and export three sizes. Quick Search and FileDraw bring the pieces together in Coastal Journal. Features sample files and a development build.') }}</p>
    </figure>

    <section id="privacy" class="privacy-band"><div class="wrap privacy-layout">
      <div><p class="overline"><AppIcon name="lock" />{{ t('隐私与权限', 'Privacy & permissions') }}</p><h2>{{ t('文件留在你的 Mac。', 'Your files stay on your Mac.') }}</h2></div>
      <div><p>{{ t('新建文件、批量改名、图片处理与 OCR 都在本机完成。FileMint 只在你粘贴或选择从剪贴板新建时读取剪贴板。抽屉按需列出你打开的文件夹。', 'Creation, batch renaming, image processing and OCR run locally. FileMint reads the clipboard only when you paste or create a file from it. FileDraw lists folders as you open them.') }}</p>
        <p>{{ t('无需账号，也不收集使用分析。自动更新检查默认开启，每七天最多一次。你可以在「通用」关闭，也可以自行决定何时下载。', 'No account or usage analytics. Automatic update checks run at most once a week. You can switch them off in General and choose when to download.') }}</p>
        <a class="text-link" :href="page('privacy')">{{ t('阅读隐私说明', 'Read the privacy policy') }} ↗</a>
      </div>
    </div></section>

    <section id="faq" class="section-band wrap directory faq">
      <div class="chapter-copy"><h2>{{ t('安装前', 'Before you install') }}</h2><a class="text-link" :href="page('install')">{{ t('安装指南', 'Installation guide') }} ↗</a></div>
      <div>
        <details v-for="question in questions" :key="question[0]"><summary>{{ question[0] }}</summary><p>{{ question[1] }}</p></details>
      </div>
    </section>

    <section id="download" class="download-band"><div class="wrap">
      <img :src="productIcon" width="76" height="76" loading="lazy" alt="">
      <div><h2>{{ t('下载 FileMint', 'Get FileMint') }}</h2><p>{{ t('M 系列 Mac · macOS 13 或更高版本 · 非商业使用免费', 'M-series Macs · macOS 13 or later · Free for non-commercial use') }}</p></div>
      <div class="download-links"><a class="button-primary" :href="LATEST_RELEASE_URL"><AppIcon name="download" />{{ t('下载 Mac 版', 'Download for Mac') }}</a><LatestRelease :lang="lang" /></div>
      <div class="install-command">
        <code>{{ command }}</code>
        <button type="button" @click="copyCommand" :aria-label="t('拷贝 Homebrew 安装命令', 'Copy Homebrew installation command')"><AppIcon name="copy" /></button>
      </div>
      <p role="status" class="copy-status">{{ copyResult }}</p>
    </div>
    </section>

    <aside id="fold" class="fold-note wrap">
      <img :src="withBase('/images/current/fold-08.png')" alt="" width="82" height="82" loading="lazy">
      <div>
        <strong>{{ t('今天就改到这儿。', 'Done for the day.') }}</strong>
        <a :href="withBase('/extras/filemint-fold.zip')" class="text-link" download>
          {{ t('带走 8 张折角纸表情', 'Get 8 stickers with Chinese captions') }} <span>GIF + PNG ↓</span>
        </a>
      </div>
    </aside>
  </main>
</template>
