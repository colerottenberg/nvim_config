-- Custom Markdown snippets. Loaded by luasnip.loaders.from_lua (luasnippets/ on
-- the runtimepath).
-- Keep common formatting, links, lists, tables, tasks, and ordinary code
-- blocks to friendly-snippets/vim-snippets; these target useful gaps.

local ls = require('luasnip')
local s = ls.snippet
local t = ls.text_node
local i = ls.insert_node
local c = ls.choice_node
local sn = ls.snippet_node
local fmt = require('luasnip.extras.fmt').fmt
local rep = require('luasnip.extras').rep

return {
  -- Document structure -------------------------------------------------------
  s(
    { trig = 'front', desc = 'YAML front matter' },
    fmt('---\ntitle: "{}"\ndescription: "{}"\ndate: {}\ntags: [{}]\n---\n\n{}', {
      i(1, 'Title'),
      i(2, 'Short description'),
      i(3, 'YYYY-MM-DD'),
      i(4, 'tag'),
      i(0),
    })
  ),
  s(
    { trig = 'details', desc = 'HTML details block' },
    fmt('<details>\n<summary>{}</summary>\n\n{}\n\n</details>', {
      i(1, 'Summary'),
      i(0, 'Details'),
    })
  ),
  s(
    { trig = 'callout', desc = 'GitHub-style callout' },
    fmt('> [!{}]\n> {}', {
      c(1, { t('NOTE'), t('TIP'), t('IMPORTANT'), t('WARNING'), t('CAUTION') }),
      i(0, 'Explain the important point here.'),
    })
  ),

  -- Code and diagrams -------------------------------------------------------
  s(
    { trig = 'fence', desc = 'Fenced code block' },
    fmt('```{}\n{}\n```', {
      c(1, { t('text'), t('bash'), t('json'), t('lua'), t('python'), t('vim') }),
      i(0),
    })
  ),
  s(
    { trig = 'merm', desc = 'Mermaid diagram' },
    fmt('```mermaid\n{}\n{}\n```', {
      c(1, {
        t('flowchart TD'),
        t('sequenceDiagram'),
        t('classDiagram'),
        t('stateDiagram-v2'),
        t('erDiagram'),
        t('gitGraph'),
      }),
      i(0, 'A[Start] --> B[End]'),
    })
  ),
  s({ trig = 'mathb', desc = 'Display math block' }, fmt('$$\n{}\n$$', { i(0) })),

  -- References and inline HTML ---------------------------------------------
  s(
    { trig = 'fn', desc = 'Footnote with definition' },
    fmt('[^{}]\n\n[^{}]: {}', {
      i(1, '1'),
      rep(1),
      i(0, 'Footnote text'),
    })
  ),
  s(
    { trig = 'lref', desc = 'Reference-style link definition' },
    fmt('[{}]: {}{}\n{}', {
      i(1, 'label'),
      i(2, 'https://example.com'),
      c(3, {
        t(''),
        sn(nil, fmt(' "{}"', { i(1, 'Title') })),
      }),
      i(0),
    })
  ),
  s({ trig = 'kbd', desc = 'Keyboard key markup' }, fmt('<kbd>{}</kbd>', { i(0, 'Ctrl+K') })),
  s({ trig = 'mcom', desc = 'Markdown comment' }, fmt('<!-- {} -->', { i(0, 'comment') })),
  s({ trig = 'lgtm', desc = 'Looks Good to Me' }, t('Looks Good to Me!')),
  s(
    { trig = 'badge', desc = 'Linked badge' },
    fmt('[![{}]({})]({})', {
      i(1, 'build status'),
      i(2, 'badge URL'),
      i(0, 'target URL'),
    })
  ),
}
