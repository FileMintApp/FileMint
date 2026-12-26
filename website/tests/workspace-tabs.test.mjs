import assert from 'node:assert/strict'
import { readFileSync, statSync } from 'node:fs'
import { createRequire } from 'node:module'
import test from 'node:test'
import { createMarkdownRenderer } from 'vitepress'
import { fileURLToPath } from 'node:url'
import config from '../.vitepress/config.ts'

// Use the same Vue compiler that VitePress uses for the production page.
const { parse, compileTemplate } = createRequire(import.meta.resolve('vitepress'))('vue/compiler-sfc')
// VitePress caches the renderer. Configure it before the Markdown tests run.
const root = fileURLToPath(new URL('../', import.meta.url))
const md = await createMarkdownRenderer(root, config.markdown, '/FileMint/')
const region = (source, name) => source.split('<!-- #region ' + name + ' -->')[1].split('<!-- #endregion ' + name + ' -->')[0]

test('workspace controls precede the focusable selected panel in the template', () => {
  const filename = new URL('../.vitepress/theme/LandingPage.vue', import.meta.url)
  const { descriptor, errors } = parse(readFileSync(filename, 'utf8'), { filename: filename.pathname })
  assert.deepEqual(errors, [])
  const attribute = (element, key) => element.props?.find((prop) => prop.name === key)?.value?.content
  const main = descriptor.template.ast.children.find((node) => node.tag === 'main')
  const workspace = main.children.find((node) => node.tag === 'section' && attribute(node, 'class')?.includes('masthead'))
  const controls = workspace.children.filter((node) => ['tablist', 'tabpanel'].includes(attribute(node, 'role')))
  assert.deepEqual(controls.map((node) => attribute(node, 'role')), ['tablist', 'tabpanel'])
  const [tabs, panel] = controls
  const intro = workspace.children.find(node => node.tag === 'header')
  const links = intro.children.find(node => attribute(node, 'class') === 'hero-actions').children
    .filter(node => node.tag === 'a')
  assert.deepEqual(links.map(node => attribute(node, 'href') ??
    node.props.find(prop => prop.arg?.content === 'href')?.exp.content),
    ['LATEST_RELEASE_URL', 'drawerDemo'])
  assert.ok(links.every(node => !node.props.some(prop => prop.name === 'if')))
  const cover = workspace.children.find(node => attribute(node, 'id') === 'coast-shot')
  assert.ok(cover && workspace.children.indexOf(cover) < workspace.children.indexOf(tabs))
  const recordings = cover.children.find(node => node.tag === 'figcaption').children
    .find(node => attribute(node, 'class') === 'more-films')
  assert.deepEqual(recordings.children.map(node => attribute(node, 'href')), ['#file-drawer-demo', '#filemint-film'])
  assert.equal(attribute(panel, 'tabindex'), '0')
  const tab = tabs.children.find((node) => attribute(node, 'role') === 'tab')
  assert.equal(attribute(tab, 'aria-controls'), attribute(panel, 'id'))
})

test('the FileDraw cover opens a localized short only on request, with both cuts and captions', () => {
  const landing = readFileSync(root + '.vitepress/theme/LandingPage.vue', 'utf8')
  const cover = landing.match(/<figure id="coast-shot"[\s\S]*?<\/figure>/)?.[0]
  assert.ok(cover)
  assert.match(cover, /<button[^>]*@click="playShort"/)
  assert.match(cover, /<video v-else[^>]*controls playsinline preload="none"/)
  assert.match(cover, /<track kind="captions" :srclang="lang"/)
  assert.doesNotMatch(cover, /autoplay/)
  for (const [lang, prefix, file] of [['zh', '', 'README.zh-CN.md'], ['en', 'en/', 'README.md']]) {
    const intro = readFileSync(root + '../' + file, 'utf8').split('<details>')[0]
    const link = `href="https://filemintapp.github.io/FileMint/${prefix}#coast-shot"`
    assert.equal(intro.split(link).length - 1, 2, 'text and cover should both link to the short')
    assert.ok(intro.includes(`${link}><img src="website/public/images/current/coast-share-${lang}.jpg"`))
    const captions = readFileSync(root + `public/videos/coast-${lang}.vtt`, 'utf8')
    assert.match(captions, /^WEBVTT[\s\S]*--> 00:00:18\.000/)
    for (const cut of ['coast', 'coast-portrait']) {
      assert.ok(statSync(root + `public/videos/${cut}-${lang}.mp4`).size > 0)
      assert.ok(statSync(root + `public/images/current/${cut}-${lang}.webp`).size > 0)
    }
  }
})

test('both README disclosures and the website offer one sticker pack with static previews', () => {
  const landing = readFileSync(root + '.vitepress/theme/LandingPage.vue', 'utf8')
  const pack = 'extras/filemint-fold.zip'
  assert.ok(landing.includes(`withBase('/${pack}')`))
  assert.ok(statSync(root + 'public/' + pack).size > 0)
  for (const file of ['README.md', 'README.zh-CN.md']) {
    const details = readFileSync(root + '../' + file, 'utf8').split('<details>').at(-1)
    assert.ok(details.includes(`https://filemintapp.github.io/FileMint/${pack}`))
    for (const name of ['fold-01', 'fold-05', 'fold-08']) {
      const path = `public/images/current/${name}.png`
      assert.ok(details.includes('website/' + path))
      assert.ok(statSync(root + path).size > 0)
    }
  }
})

test('both README posters lead to the product film, separate from the FileDraw walkthrough', () => {
  const landing = readFileSync(root + '.vitepress/theme/LandingPage.vue', 'utf8')
  const film = landing.match(/<figure id="filemint-film"[\s\S]*?<\/figure>/)?.[0]
  assert.ok(film)
  assert.match(film, /<video[^>]*controls playsinline preload="none"/)
  assert.doesNotMatch(film, /autoplay/)
  assert.match(film, /<track[^>]*srclang="en"[^>]*filemint-film-en\.vtt/)
  assert.ok(readFileSync(root + 'public/videos/filemint-film-en.vtt', 'utf8').startsWith('WEBVTT'))
  for (const [lang, prefix, file] of [['zh', '', 'README.zh-CN.md'], ['en', 'en/', 'README.md']]) {
    const readme = readFileSync(root + '../' + file, 'utf8')
    const anchor = 'https://filemintapp.github.io/FileMint/' + prefix + '#filemint-film'
    assert.ok(readme.includes(`href="${anchor}"><img src="website/public/images/current/filemint-film-${lang}.webp"`))
    for (const cut of ['filemint-film', 'filemint-film-portrait']) {
      const mp4 = `public/videos/${cut}-zh.mp4`
      assert.ok(readme.includes(`href="website/${mp4}"`))
      assert.ok(statSync(root + mp4).size > 0)
      assert.ok(statSync(root + `public/images/current/${cut}-${lang}.webp`).size > 0)
    }
  }
})

test('both guides preserve literal tokens in single-file and project examples', () => {
  for (const filename of ['guide.md', 'en/guide.md']) {
    const markdown = readFileSync(root + filename, 'utf8')
    for (const [section, tokens] of [
      ['filename-rules', ['{{date}}', '{{year}}', '{{project}}', '{{fileName}}', '{{project}}-{{date}}.md']],
      ['project-variables', ['{{client}}-{{project}}', '{{year}}/{{project}}-{{date}}.md']]
    ]) {
      const examples = markdown.split('{#' + section + '}')[1].split('\n### ')[0]
      const { code, errors } = compileTemplate({ source: md.render(examples), filename, id: 'guide' })
      assert.deepEqual(errors, [])
      for (const token of tokens) assert.ok(code.includes(token), filename + ' lost ' + token)
    }
  }
})

test('workflow links resolve to the same localized instructions on GitHub and the site', () => {
  const links = region(readFileSync(root + 'index.md', 'utf8'), 'preview-links')
  const landing = readFileSync(root + '.vitepress/theme/LandingPage.vue', 'utf8')
  assert.equal(landing.match(/id="workflows"/g)?.length, 1, 'the workspace selector must not intercept Workflows links')
  assert.match(landing, /<section id="workflows"[\s\S]*?<slot name="preview"\s*\/>/)
  assert.ok(landing.includes('id="development-preview"'), 'preserve existing bookmarks')
  for (const [prefix, readme] of [['', 'README.zh-CN.md'], ['en/', 'README.md']]) {
    const { nav } = config.locales[prefix ? 'en' : 'root'].themeConfig
    assert.equal(nav.find(item => item.link === '/' + prefix + '#workflows')?.target, '_self')
    const homepage = readFileSync(root + prefix + 'index.md', 'utf8')
    assert.ok(homepage.includes(readme + '#preview'))
    if (prefix) assert.ok(homepage.includes('index.md#preview-links'))
    const source = readFileSync(root + '../' + readme, 'utf8')
    const preview = region(source, 'preview')
    const html = md.render(preview + '\n' + links)
    const guide = readFileSync(root + prefix + 'guide.md', 'utf8')
    for (const id of ['drawer-drag', 'drawer-collection', 'rename-presets', 'resize-sets', 'project-variables', 'scan-qr-code', 'external-disks']) {
      assert.ok(html.includes('href="./guide.html#' + id + '"'), readme + ' missing local link to ' + id)
      assert.ok(source.includes('[' + id + ']: https://filemintapp.github.io/FileMint/' + prefix + 'guide.html#' + id))
      const section = guide.split('{#' + id + '}')[1].split('\n#')[0]
      assert.match(section, /class="doc-tip"/)
      assert.doesNotMatch(section, /开发预览|development preview/i)
    }
  }
})

test('project workflows render the bilingual README checklist and link to published instructions', () => {
  const landing = readFileSync(root + '.vitepress/theme/LandingPage.vue', 'utf8')
  const projects = landing.split('<section id="roadmap"')[1].split('</section>')[0]
  assert.match(projects, /<slot\s*\/>/)
  for (const [prefix, readme] of [['', 'README.zh-CN.md'], ['en/', 'README.md']]) {
    const homepage = readFileSync(root + prefix + 'index.md', 'utf8')
    assert.ok(homepage.includes(readme + '#roadmap'))
    const source = region(readFileSync(root + '../' + readme, 'utf8'), 'roadmap')
    const html = md.render(source)
    assert.equal(html.match(/type="checkbox" disabled checked/g)?.length, 4)
    const guide = readFileSync(root + prefix + 'guide.md', 'utf8')
    for (const id of ['template-library', 'project-folders', 'first-file', 'creation-recovery']) {
      assert.ok(projects.includes("guide('" + id + "', '" + id + "')"))
      const section = guide.split('{#' + id + '}')[1].split('\n#')[0]
      assert.ok(section.trim(), id + ' missing instructions')
      assert.doesNotMatch(section, /开发预览|development preview/i)
    }
  }
})
