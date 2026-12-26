import { existsSync } from 'node:fs'
import { defineConfig, type HeadConfig } from 'vitepress'

const repository = 'https://github.com/FileMintApp/FileMint'
const siteUrl = 'https://filemintapp.github.io/FileMint/'
const base = process.env.SITE_BASE ?? '/'
const publicAsset = (path: string) => `${base.replace(/\/$/, '')}/${path}`
const pageUrl = (path: string) => new URL(path.replace(/(^|\/)index\.md$/, '$1').replace(/\.md$/, '.html'), siteUrl).href

export default defineConfig({
  base,
  title: 'FileMint',
  description: 'Open folders from the screen edge with FileDraw. Use FileMint to create files from Finder, rename batches and process images on your Mac.',
  sitemap: {
    hostname: siteUrl,
    transformItems: (items) => items.filter((item) => !/(^|\/)404\.html$/.test(item.url))
  },
  transformHead({ pageData, title, description }) {
    if (/(^|\/)404\.md$/.test(pageData.relativePath)) {
      return [['meta', { name: 'robots', content: 'noindex' }]]
    }
    const english = pageData.relativePath.startsWith('en/')
    const chineseSource = pageData.relativePath.replace(/^en\//, '')
    const englishSource = `en/${chineseSource}`
    const translatedSource = english ? chineseSource : englishSource
    const canonical = pageUrl(pageData.relativePath)
    const language = english ? 'en' : 'zh'
    const [image, width, height] = chineseSource === 'index.md'
      ? ['current/coast-share', '1600', '840']
      : chineseSource === 'new-file.md'
        ? ['finder-create-menu', '920', '365']
        : ['current/workspaces', '1520', '760']
    const cover = new URL(`images/${image}-${language}.jpg`, siteUrl).href
    const head: HeadConfig[] = [
      ['link', { rel: 'canonical', href: canonical }],
      ['meta', { property: 'og:type', content: 'website' }],
      ['meta', { property: 'og:image', content: cover }],
      ['meta', { property: 'og:image:type', content: 'image/jpeg' }],
      ['meta', { property: 'og:image:width', content: width }],
      ['meta', { property: 'og:image:height', content: height }],
      ['meta', { name: 'twitter:image', content: cover }],
      ['meta', { property: 'og:site_name', content: 'FileMint' }],
      ['meta', { property: 'og:title', content: title }],
      ['meta', { property: 'og:description', content: description }],
      ['meta', { property: 'og:url', content: canonical }],
      ['meta', { property: 'og:locale', content: english ? 'en_US' : 'zh_CN' }],
      ['meta', { name: 'twitter:title', content: title }],
      ['meta', { name: 'twitter:description', content: description }]
    ]
    if (existsSync(new URL(`../${translatedSource}`, import.meta.url))) {
      head.push(
        ['link', { rel: 'alternate', hreflang: 'zh-Hans', href: pageUrl(chineseSource) }],
        ['link', { rel: 'alternate', hreflang: 'en-US', href: pageUrl(englishSource) }],
        ['meta', { property: 'og:locale:alternate', content: english ? 'zh_CN' : 'en_US' }]
      )
    }
    return head
  },
  markdown: {
    image: { lazyLoading: true },
    config(md) {
      // Render the same GitHub task lists used by the README includes.
      md.core.ruler.after('inline', 'task-lists', (state) => {
        for (let index = 2; index < state.tokens.length; index++) {
          const token = state.tokens[index]
          const item = state.tokens[index - 2]
          const first = token.children?.[0]
          if (token.type !== 'inline' || item.type !== 'list_item_open' || first?.type !== 'text') continue
          const marker = /^\[([ xX])\]\s+/.exec(first.content)
          if (!marker) continue
          first.content = first.content.slice(marker[0].length)
          const label = md.utils.escapeHtml(token.children!.map((child) => child.content).join(''))
          const checkbox = new state.Token('html_inline', '', 0)
          checkbox.content = `<input class="task-checkbox" type="checkbox" disabled${marker[1] === ' ' ? '' : ' checked'} aria-label="${label}"> `
          token.children!.unshift(checkbox)
          item.attrJoin('class', 'task-list-item')
        }
      })
    }
  },
  head: [
    ['meta', { name: 'theme-color', content: '#203a2f' }],
    ['meta', { name: 'twitter:card', content: 'summary_large_image' }],
    ['meta', { name: 'apple-mobile-web-app-title', content: 'FileMint' }],
    ['link', { rel: 'icon', href: publicAsset('favicon.ico'), sizes: 'any' }],
    ['link', { rel: 'icon', type: 'image/png', href: publicAsset('favicon-16x16.png'), sizes: '16x16' }],
    ['link', { rel: 'icon', type: 'image/png', href: publicAsset('favicon-32x32.png'), sizes: '32x32' }],
    ['link', { rel: 'apple-touch-icon', href: publicAsset('apple-touch-icon.png'), sizes: '180x180' }],
    ['link', { rel: 'manifest', href: publicAsset('site.webmanifest') }]
  ],
  locales: {
    root: {
      label: '简体中文',
      lang: 'zh-Hans',
      title: 'FileMint',
      description: '用 FileDraw 从 Mac 屏幕边缘打开文件夹。FileMint 也支持 Finder 右键新建文件、批量重命名和本机图片处理。',
      themeConfig: {
        outline: { level: 'deep', label: '本页目录' },
        nav: [
          { text: 'FileDraw', link: '/#file-drawer' },
          { text: '快捷搜索', link: '/#quick-search' },
          // Use native fragment navigation so Tab continues at the first guide link.
          { text: '常用操作', link: '/#workflows', target: '_self' },
          { text: '工具箱', link: '/#features' },
          { text: '在线体验', link: '/filedraw-demo' },
          { text: '帮助', items: [
            { text: '使用指南', link: '/guide' }, { text: '安装指南', link: '/install' },
            { text: '隐私说明', link: '/privacy' }, { text: '更新记录', link: `${repository}/releases` }
          ] },
          { text: '下载', link: '/#download' }
        ],
        footer: {
          message: '非商业使用免费。商业使用须取得书面授权或另购商业许可。',
          copyright: 'Copyright © XiaoDaiGua-Ray'
        }
      }
    },
    en: {
      label: 'English',
      lang: 'en-US',
      link: '/en/',
      title: 'FileMint',
      description: 'Open folders from the screen edge with FileDraw. Use FileMint to create files from Finder, rename batches and process images on your Mac.',
      themeConfig: {
        nav: [
          { text: 'FileDraw', link: '/en/#file-drawer' },
          { text: 'Quick Search', link: '/en/#quick-search' },
          { text: 'Workflows', link: '/en/#workflows', target: '_self' },
          { text: 'Toolkit', link: '/en/#features' },
          { text: 'Live demo', link: '/en/filedraw-demo' },
          { text: 'Help', items: [
            { text: 'User guide', link: '/en/guide' }, { text: 'Installation', link: '/en/install' },
            { text: 'Privacy', link: '/en/privacy' }, { text: 'Releases', link: `${repository}/releases` }
          ] },
          { text: 'Download', link: '/en/#download' }
        ],
        footer: {
          message: 'Free for personal and non-commercial use. Commercial use requires authorization.',
          copyright: 'Copyright © XiaoDaiGua-Ray'
        }
      }
    }
  },
  themeConfig: {
    search: {
      provider: 'local',
      options: {
        locales: {
          root: {
            translations: {
              button: { buttonText: '搜索指南', buttonAriaLabel: '搜索指南' },
              modal: {
                displayDetails: '切换详细列表',
                backButtonTitle: '关闭搜索',
                noResultsText: '没有找到相关内容',
                resetButtonTitle: '清除搜索',
                footer: {
                  selectText: '打开', navigateText: '切换', closeText: '关闭',
                  navigateUpKeyAriaLabel: '向上键', navigateDownKeyAriaLabel: '向下键',
                  selectKeyAriaLabel: '回车键', closeKeyAriaLabel: '退出键'
                }
              }
            }
          },
          en: {
            translations: {
              button: { buttonText: 'Search guides', buttonAriaLabel: 'Search guides' },
              modal: { displayDetails: 'Toggle detailed results' }
            }
          }
        }
      }
    },
    logo: { src: '/apple-touch-icon.png', alt: '' },
    siteTitle: 'FileMint',
    socialLinks: [{ icon: 'github', link: repository }],
    outline: { level: 'deep', label: 'On this page' },
    docFooter: { prev: false, next: false }
  }
})
