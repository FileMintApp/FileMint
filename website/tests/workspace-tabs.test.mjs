import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { createRequire } from 'node:module'
import test from 'node:test'
import { createMarkdownRenderer } from 'vitepress'
import { fileURLToPath } from 'node:url'
import config from '../.vitepress/config.ts'

// Use the same Vue compiler that VitePress uses for the production page.
const { parse, compileTemplate } = createRequire(import.meta.resolve('vitepress'))('vue/compiler-sfc')
// VitePress caches the renderer. Configure it before either Markdown test runs.
const root = fileURLToPath(new URL('../', import.meta.url))
const md = await createMarkdownRenderer(root, config.markdown, '/FileMint/')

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
  assert.equal(attribute(panel, 'tabindex'), '0')
  const tab = tabs.children.find((node) => attribute(node, 'role') === 'tab')
  assert.equal(attribute(tab, 'aria-controls'), attribute(panel, 'id'))
})

test('both guides compile filename examples as literal text, including the body variable', () => {
  for (const filename of ['guide.md', 'en/guide.md']) {
    const markdown = readFileSync(root + filename, 'utf8')
    const examples = markdown.split('{#filename-rules}')[1].split('\n### ')[0]
    const { code, errors } = compileTemplate({ source: md.render(examples), filename, id: 'guide' })
    assert.deepEqual(errors, [])
    for (const token of ['{{date}}', '{{year}}', '{{project}}', '{{fileName}}', '{{project}}-{{date}}.md']) {
      assert.ok(code.includes(token), filename + ' lost ' + token)
    }
  }
})

test('the bilingual development preview renders the README include and links to the matching guide sections', () => {
  const landing = readFileSync(root + '.vitepress/theme/LandingPage.vue', 'utf8')
  const preview = landing.split('<section id="roadmap"')[1].split('</section>')[0]
  assert.match(preview, /<slot\s*\/>/)
  for (const [prefix, readme] of [['', 'README.zh-CN.md'], ['en/', 'README.md']]) {
    const homepage = readFileSync(root + prefix + 'index.md', 'utf8')
    assert.ok(homepage.includes(readme + '#roadmap'))
    const source = readFileSync(root + '../' + readme, 'utf8').split('<!-- #region roadmap -->')[1].split('<!-- #endregion roadmap -->')[0]
    const html = md.render(source)
    assert.equal(html.match(/type="checkbox" disabled checked/g)?.length, 4)
    const guide = readFileSync(root + prefix + 'guide.md', 'utf8')
    for (const id of ['template-library', 'project-folders', 'first-file', 'creation-recovery']) {
      assert.ok(preview.includes("guide('" + id + "', '" + id + "')"))
      const section = guide.split('{#' + id + '}')[1].split('\n#')[0]
      assert.match(section, /class="doc-preview"/)
    }
  }
})
