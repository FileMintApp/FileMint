<script setup>
import { computed, nextTick, onBeforeUnmount, onMounted, ref, watch } from 'vue'
import { withBase } from 'vitepress'
import DemoIcon from './FileDrawDemoIcon.vue'
import FileDrawPanel from './FileDrawPanel.vue'
import { demoDisplay, drawerFrame, drawerPositions, previewFrame } from './filedraw-demo.mjs'
import { createGenieRenderer, genieClip, genieMesh, genieOpacity } from './filedraw-genie.mjs'
import { LATEST_RELEASE_URL } from './release.mjs'

const props = defineProps({ lang: { type: String, default: 'zh' } })
const t = (zh, en) => props.lang === 'en' ? en : zh
const prefix = computed(() => t('', '/en'))
const appIcon = withBase('/apple-touch-icon.png')
const position = ref('right')
const anchor = computed(() => drawerPositions.find(({ id }) => id === position.value))
const frame = computed(() => drawerFrame(anchor.value))
const open = ref(true)
const visual = ref('live')
const active = ref(true)
const pinned = ref(false)
const screen = ref(null)
const scale = ref(0)
const panel = ref(null)
const ready = computed(() => open.value && visual.value === 'live')
const canInteract = computed(() => ready.value && !panel.value?.overlay)
const toggle = ref(null)
const canvas = ref(null)
const genieLayer = ref(null)
const genieBackdrop = ref(null)
let opener
let sizeObserver
let reduceMotion
let renderer
let textureSource
let motion
let animationFrame
let generation = 0

const pixelBox = (prefix, { x, y, width, height }) => ({
  ['--' + prefix + '-x']: x + 'px',
  ['--' + prefix + '-y']: y + 'px',
  ['--' + prefix + '-width']: width + 'px',
  ['--' + prefix + '-height']: height + 'px'
})
const desktopStyle = computed(() => ({
  '--display-width': demoDisplay.width + 'px',
  '--display-height': demoDisplay.height + 'px',
  '--display-menu': demoDisplay.menu + 'px',
  '--display-scale': scale.value,
  '--fd-coast': 'url("' + withBase('/images/coast-1500.webp') + '")',
  ...pixelBox('drawer', frame.value),
  ...pixelBox('peek', previewFrame(frame.value))
}))

onMounted(() => {
  const measure = width => { scale.value = width / demoDisplay.width }
  measure(screen.value.clientWidth)
  sizeObserver = new ResizeObserver(([entry]) => measure(entry.contentRect.width))
  sizeObserver.observe(screen.value)
  reduceMotion = window.matchMedia('(prefers-reduced-motion: reduce)')
  reduceMotion.addEventListener('change', motionPreferenceChanged)
})
onBeforeUnmount(() => {
  generation += 1
  cancelAnimationFrame(animationFrame)
  sizeObserver?.disconnect()
  reduceMotion?.removeEventListener('change', motionPreferenceChanged)
  renderer?.dispose()
})

function motionPreferenceChanged() {
  if (reduceMotion.matches) finishTransition(true)
}
watch(position, () => finishTransition())

function finishTransition(focus = false) {
  generation += 1
  cancelAnimationFrame(animationFrame)
  motion = undefined
  visual.value = open.value ? 'live' : 'closed'
  if (focus && open.value) {
    nextTick(() => {
      if (open.value && visual.value === 'live' &&
          [opener, document.body].includes(document.activeElement)) panel.value?.focusFiles()
    })
  }
}

function paintMotion(progress) {
  motion.progress = progress
  const vertices = motion.mesh.vertices(progress)
  genieLayer.value.style.opacity = genieOpacity(progress)
  genieBackdrop.value.style.clipPath = genieClip(motion.mesh, vertices)
  renderer.draw(vertices, motion.mesh.indices.length)
}

function playMotion() {
  cancelAnimationFrame(animationFrame)
  const from = motion.progress
  const to = open.value ? 0 : 1
  const duration = 500 * Math.abs(to - from)
  if (!duration) {
    finishTransition(true)
    return
  }
  const start = performance.now()
  const tick = now => {
    const amount = Math.min(1, Math.max(0, (now - start) / duration))
    paintMotion(from + (to - from) * amount)
    if (amount < 1) animationFrame = requestAnimationFrame(tick)
    else finishTransition(true)
  }
  animationFrame = requestAnimationFrame(tick)
}

async function transitionDrawer() {
  if (reduceMotion?.matches || !canvas.value) {
    finishTransition(true)
    return
  }
  if (motion) {
    playMotion()
    return
  }
  if (open.value === (visual.value === 'live')) {
    finishTransition(true)
    return
  }

  const request = ++generation
  const snapshotFrame = frame.value
  const snapshotAnchor = anchor.value
  try {
    renderer ??= createGenieRenderer(canvas.value)
    if (!renderer) {
      finishTransition(true)
      return
    }

    const { toCanvas } = await (textureSource ??= import('html-to-image'))
    if (request !== generation) return
    const image = await toCanvas(panel.value.snapshotSource(), {
      width: snapshotFrame.width, height: snapshotFrame.height, skipFonts: true,
      pixelRatio: Math.max(1, Math.min(2, devicePixelRatio * scale.value))
    })
    if (request !== generation) return
    const mesh = genieMesh(snapshotFrame, snapshotAnchor)
    if (!renderer.prepare(mesh, image)) {
      finishTransition(true)
      return
    }
    const from = open.value ? 1 : 0
    motion = { progress: from, mesh }
    paintMotion(from)
    visual.value = 'animating'
    playMotion()
  } catch {
    if (request === generation) finishTransition(true)
  }
}

function toggleDrawer(trigger) {
  if (open.value) {
    open.value = false
    const returnFocus = trigger ?? opener ?? toggle.value
    returnFocus?.focus({ preventScroll: true })
  } else {
    opener = trigger ?? toggle.value
    active.value = true
    open.value = true
  }
  transitionDrawer()
}

function onShortcut(event) {
  if (event.defaultPrevented || event.isComposing || event.target.closest('input:not([type=radio]), textarea, select')) return
  const native = event.ctrlKey && event.altKey && !event.metaKey && !event.shiftKey &&
    !event.getModifierState('AltGraph') && (event.code === 'KeyD' || event.key.toLowerCase() === 'd')
  const local = event.target === toggle.value && event.key.toLowerCase() === 'd' &&
    !event.altKey && !event.ctrlKey && !event.metaKey && !event.shiftKey
  if (!native && !local) return
  event.preventDefault()
  if (event.repeat) return
  if (open.value && !active.value) {
    active.value = true
    panel.value?.focusFiles()
  } else toggleDrawer(local ? toggle.value : undefined)
}

function activateDesktop(event) {
  if (!open.value || event.target.closest('.fd-workarea, button')) return
  if (pinned.value) active.value = false
  else toggleDrawer()
}
</script>

<template>
  <main class="filedraw-demo" @keydown="onShortcut">
    <header class="fd-intro">
      <div class="fd-identity">
        <img :src="appIcon" alt="" width="50" height="50">
        <div>
          <h1>FileDraw <span>{{ t('交互预览', 'Interactive preview') }}</span></h1>
          <p>{{ t('开发版网页模拟，仅使用示例文件。', 'Browser simulation of a development build with sample files only.') }}</p>
        </div>
      </div>
      <nav class="fd-reference-links" :aria-label="t('FileDraw 相关链接', 'More about FileDraw')">
        <a :href="withBase(prefix + '/#file-drawer-demo')"><DemoIcon name="play" />{{ t('实机演示', 'App walkthrough') }}</a>
        <a :href="withBase(prefix + '/guide.html#file-drawer')"><DemoIcon name="book" />{{ t('使用指南', 'User guide') }}</a>
      </nav>
    </header>

    <section class="fd-stage" :aria-label="t('FileDraw 桌面模拟', 'FileDraw desktop simulation')">
      <div class="fd-device">
        <div class="fd-lid">
          <div ref="screen" class="fd-screen">
            <div class="fd-desktop" :style="desktopStyle" :data-active="active" :data-visual="visual" @click="activateDesktop">
              <div class="fd-menubar" aria-hidden="true">
                <div class="fd-app-menu">
                  <DemoIcon name="apple" /><b>{{ t('访达', 'Finder') }}</b>
                  <span>{{ t('文件', 'File') }}</span><span>{{ t('编辑', 'Edit') }}</span><span>{{ t('显示', 'View') }}</span>
                  <span>{{ t('前往', 'Go') }}</span><span>{{ t('窗口', 'Window') }}</span><span>{{ t('帮助', 'Help') }}</span>
                </div>
                <div class="fd-system-status">
                  <span class="fd-menu-mint"></span>
                  <span class="fd-input-source">{{ t('拼', 'A') }}</span>
                  <DemoIcon name="battery" class="fd-status-battery" /><DemoIcon name="wifi" />
                  <DemoIcon name="search" class="fd-spotlight" /><DemoIcon name="controls" />
                  <time datetime="2026-12-10T09:41">{{ t('12月10日 周四', 'Thu Dec 10') }}<span>{{ t('09:41', '9:41 AM') }}</span></time>
                </div>
              </div>
              <div class="fd-notch" aria-hidden="true"></div>
              <div class="fd-dock" :aria-label="t('程序坞', 'Dock')">
                <span class="fd-tile fd-tile-files" aria-hidden="true"><span class="fd-folder"></span></span>
                <span class="fd-tile fd-tile-search" aria-hidden="true"><DemoIcon name="search" /></span>
                <span class="fd-tile fd-tile-documents" aria-hidden="true"><DemoIcon name="file" /></span>
                <button class="fd-tile fd-tile-mint" type="button" :aria-label="t('用 FileMint 开合文件抽屉', 'Toggle the File Drawer from the Dock')"
                  :aria-expanded="open" aria-controls="fd-drawer" @click="toggleDrawer($event.currentTarget)"><img :src="appIcon" alt=""></button>
                <span class="fd-dock-divider" aria-hidden="true"></span>
                <span class="fd-tile fd-tile-trash" aria-hidden="true"><DemoIcon name="trash" /></span>
              </div>

              <div class="fd-workarea" @focusin="active = true" @pointerdown="active = true">
                <FileDrawPanel :key="lang" ref="panel" v-model:pinned="pinned" :lang="lang" :open="open"
                  :ready="ready" @close="toggleDrawer()" />
                <div ref="genieLayer" class="fd-genie" aria-hidden="true">
                  <div ref="genieBackdrop" class="fd-genie-backdrop"></div><canvas ref="canvas" @webglcontextlost="finishTransition(true)"></canvas>
                </div>
              </div>
            </div>
          </div>
        </div>
        <div class="fd-base" aria-hidden="true"></div>
      </div>
      <p class="fd-stage-note">
        <span>{{ t('16.2 英寸 MacBook Pro 模拟桌面', 'Simulated 16.2-inch MacBook Pro') }}</span>
        <span>{{ t('不会访问本机文件或剪贴板。', 'The demo never accesses your files or clipboard.') }}</span>
      </p>
    </section>

    <aside class="fd-controls" :aria-label="t('体验设置', 'Demo controls')">
      <div class="fd-inspector">
        <fieldset class="fd-position">
          <legend>{{ t('抽屉位置', 'Drawer position') }}<span class="fd-position-name">{{ anchor[lang] }}</span></legend>
          <div class="fd-map">
            <label v-for="point in drawerPositions" :key="point.id" :title="point[lang]"
              :style="{ gridColumn: point.x * 2 + 1, gridRow: point.y * 2 + 1, '--fd-angle': Math.atan2(point.y - .5, point.x - .5) + 'rad' }">
              <input v-model="position" type="radio" name="filedraw-position" :value="point.id" :aria-label="point[lang]">
              <DemoIcon name="arrow" />
            </label>
            <DemoIcon name="desktop" class="fd-map-center" />
          </div>
        </fieldset>
        <button ref="toggle" type="button" class="fd-toggle" :aria-expanded="open" aria-controls="fd-drawer"
          aria-keyshortcuts="D Control+Alt+D" @click="toggleDrawer($event.currentTarget)">
          <DemoIcon name="drawer" /><span>{{ open ? t('收起抽屉', 'Hide drawer') : t('打开抽屉', 'Open drawer') }}</span><kbd aria-hidden="true">⌃⌥D</kbd>
        </button>
      </div>
      <div class="fd-shortcuts">
        <h2>{{ t('试试这些操作', 'Try it yourself') }}</h2>
        <button type="button" :disabled="!canInteract || !panel?.canPreview" :aria-expanded="!!panel?.quickLook"
          :title="panel?.canPreview ? undefined : t('请先选中一个示例文件', 'Select a sample file first')"
          @click="panel.togglePreview()">
          <DemoIcon name="eye" />{{ t('快速查看', 'Quick Look') }}<kbd>{{ t('空格', 'Space') }}</kbd>
        </button>
        <button type="button" :disabled="!canInteract" @click="panel.focusSearch()">
          <DemoIcon name="search" />{{ t('搜索当前文件夹', 'Search folder') }}<kbd>⌘F</kbd>
        </button>
        <button type="button" :disabled="!ready || (!canInteract && panel?.overlay !== 'actions')"
          :aria-expanded="panel?.overlay === 'actions'" aria-haspopup="dialog" @click="panel.toggleActions($event.currentTarget)">
          <DemoIcon name="more" />{{ t('文件操作', 'File actions') }}<kbd>⌘K</kbd>
        </button>
      </div>
    </aside>

    <footer class="fd-page-links">
      <a :href="withBase(prefix + '/')"><DemoIcon name="back" />{{ t('返回 FileMint', 'Back to FileMint') }}</a>
      <a :href="LATEST_RELEASE_URL"><DemoIcon name="download" />{{ t('下载 macOS 版', 'Download for Mac') }}</a>
    </footer>
  </main>
</template>

<style src="./filedraw-demo.css"></style>
