import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { createRequire } from 'node:module'
import test from 'node:test'

// Use the same Vue compiler that VitePress uses for the production page.
const { parse } = createRequire(import.meta.resolve('vitepress'))('vue/compiler-sfc')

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
