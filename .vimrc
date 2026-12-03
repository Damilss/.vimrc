" AMOLED Black Shiny for Vim
" Source palette:
" ~/.vscode/extensions/rendinjast.amoled-black-0.1.0/
"   themes/amoled-dark-shiny-color-theme.json
"
" The theme and editing settings need no plugins.  The optional ALE and
" auto-pairs plugins (see the Plugins section and README.md) add language
" server diagnostics, completion, and bracket pairing; without them installed
" the rest of this file works unchanged.  Ordinary identifiers are left pink
" by default because Vim's regex syntax engine does not classify every local
" variable the way VS Code's semantic highlighter does.  Set the following to
" 0 before sourcing this file if you prefer the theme's #EEEEEE source fallback:
"   let g:amoled_black_shiny_pink_normal = 0

" ---------- Core editing ----------
filetype plugin indent on

" Indent with 4 spaces; literal tabs still display 8 wide like other Unix
" tools.  Filetype plugins (Python, YAML, Go, make) apply their own settings.
set tabstop=8 shiftwidth=4 softtabstop=4 expandtab

" A project's .editorconfig overrides the defaults above.  The package ships
" with Vim 9.1+; on older Vims this is a silent no-op.
silent! packadd! editorconfig

" Reload files changed outside Vim (git checkout, formatters, other tools)
" when the buffer has no unsaved changes; a modified buffer still prompts.
" autoread alone only checks after shell commands, so also check on focus,
" buffer switch, and idle (updatetime).  Inside tmux, FocusGained needs
" `set -g focus-events on`.
set autoread
augroup vimrc_autoread
  autocmd!
  autocmd FocusGained,BufEnter,CursorHold * silent! checktime
augroup END

set background=dark
set number
set cursorline

" 24-bit color, except on the Linux text console, which gets a 16-color
" palette instead (see "16-color fallback" at the end of the theme).
if exists('+termguicolors')
  set termguicolors
endif

" Esc leaves Insert mode at once.  Vim waits this long (ms) for the rest of
" a key code such as an arrow key; without it, 1 second.  Inside tmux, also
" set `set -sg escape-time 10` in ~/.tmux.conf.
set ttimeout ttimeoutlen=50

" Alt-Backspace deletes the previous word in Insert mode for macOS
" Control-Backspace deletes previous word in Inser mode for linux (debian)
inoremap <M-BS> <C-W>
inoremap <C-H> <C-W>

" Ask Vim's built-in syntax files for richer highlighting.
let g:java_highlight_all = 1
let g:java_highlight_generics = 1
let g:c_functions = 1
let g:c_function_pointers = 1
let g:python_constant_highlight = 1

" Syntax-highlight the fenced languages used in this setup.  Unknown or
" unlabelled fences retain the theme's purple Markdown code-block color.
if !exists('g:markdown_fenced_languages')
  let g:markdown_fenced_languages = [
        \ 'c', 'cpp', 'java', 'python', 'swift',
        \ 'bash=sh', 'shell=sh', 'zsh=sh',
        \ 'asm', 'assembly=asm', 'riscv=asm', 'arm=asm', 'aarch64=asm'
        \ ]
endif

" ---------- Fuzzy file finder on the command line ----------
" :find <part of name> lists matching files in a popup as you type, like
" Telescope's find_files.  :sf opens the file in a split, :vert sf in a
" vertical split, :tabf in a new tab.  <Leader>ff starts a :find.
set wildmenu wildoptions=pum,fuzzy wildmode=noselect:lastused,full

" fd lists the files (hidden ones too, .git excluded, .gitignore honoured).
" Without fd, :find falls back to Vim's own 'path' search.
if executable('fd') && exists('+findfunc')
  let s:files = []
  function! FdFindFunc(cmdarg, cmdcomplete) abort
    if empty(s:files)
      let s:files = systemlist('fd --type f --hidden --exclude .git --color never')
    endif
    if !a:cmdcomplete
      " :find with no completion picked: take the best fuzzy match
      return matchfuzzy(s:files, a:cmdarg)[:0]
    endif
    return empty(a:cmdarg) ? s:files : matchfuzzy(s:files, a:cmdarg)
  endfunction
  set findfunc=FdFindFunc

  augroup vimrc_find
    autocmd!
    " Re-scan the file list each time the command line opens
    autocmd CmdlineEnter : let s:files = []
    " Pop the list up while typing a :find / :sfind / :tabfind argument
    if exists('*wildtrigger')
      autocmd CmdlineChanged : if getcmdline() =~# '^\s*\%(vert\%[ical]\s\+\)\=\%(fin\|sf\|tabf\)\a*\s'
            \ | call wildtrigger() | endif
    endif
  augroup END
endif

nnoremap <Leader>ff :find<Space>

" ---------- Plugins ----------
" vim-plug loads two plugins from ~/.vim/plugged:
"   ALE         diagnostics, completion, and navigation via language servers
"   auto-pairs  matching (), [], {}, quotes; skip/delete/Enter inside pairs
" Install them with scripts/install.sh.  If ~/.vim/autoload/plug.vim is
" missing, this section does nothing and ordinary editing is unaffected.
let s:repo_dir = fnamemodify(resolve(expand('<sfile>:p')), ':h')

" ALE reads these when it loads, so they must be set before plug#end().
let g:ale_completion_enabled = 1

" Java: jdtls (the Eclipse JDT language server) gives completion and gd/gr/K;
" without it, javac only reports errors.  An explicit g:ale_java_eclipselsp_path
" wins; then Homebrew's jdtls, then Debian's.  jdtls itself needs Java 21+.
function! s:FindJdtls() abort
  if !executable('java')
    return ''
  endif
  if exists('g:ale_java_eclipselsp_path')
    return g:ale_java_eclipselsp_path
  endif
  for l:path in ['/opt/homebrew/opt/jdtls/libexec', '/usr/local/opt/jdtls/libexec',
        \ '/usr/share/java/jdtls']
    if !empty(glob(l:path . '/plugins/org.eclipse.equinox.launcher_*.jar', 1, 1))
      return l:path
    endif
  endfor
  return ''
endfunction

if !exists('s:jdtls')
  let s:jdtls = s:FindJdtls()
endif
if !empty(s:jdtls)
  let g:ale_java_eclipselsp_path = s:jdtls
endif

" Only the linters listed here run; other filetypes are left alone.
" sh buffers switch to bash-language-server when it can start (s:ShLinters).
let g:ale_linters_explicit = 1
let g:ale_linters = extend(get(g:, 'ale_linters', {}), {
      \ 'c': ['clangd'],
      \ 'cpp': ['clangd'],
      \ 'sh': ['shellcheck'],
      \ 'python': ['ruff', 'pyright'],
      \ 'java': empty(s:jdtls) ? ['javac'] : ['eclipselsp'],
      \ 'swift': ['sourcekitlsp'],
      \ 'javascript': ['tsserver'],
      \ 'javascriptreact': ['tsserver'],
      \ 'typescript': ['tsserver'],
      \ 'typescriptreact': ['tsserver'],
      \ }, 'keep')
" Check while typing (after a short pause), on leaving Insert mode, and on
" save.  Nothing is fixed or reformatted automatically.
let g:ale_lint_on_text_changed = 'always'
let g:ale_lint_on_insert_leave = 1
let g:ale_lint_on_save = 1
let g:ale_fix_on_save = 0
let g:ale_sign_column_always = 1
let g:ale_echo_msg_format = '[%linter%] %severity%: %s'
let g:ale_virtualtext_cursor = 'current'
" :ALEHover and :ALEDetail open a popup instead of the message line.
let g:ale_floating_preview = 1

" clangd: an explicit g:ale_c_clangd_executable / g:ale_cpp_clangd_executable
" wins; then PATH (Xcode's /usr/bin/clangd on macOS, apt's clangd on Debian);
" then Homebrew LLVM, which is keg-only and so not on PATH.  Brew is asked at
" most once per Vim session.
function! s:FindClangd() abort
  if executable('clangd')
    return 'clangd'
  endif
  if has('mac') && executable('brew')
    let l:prefix = trim(system('brew --prefix llvm 2>/dev/null'))
    if v:shell_error == 0 && executable(l:prefix . '/bin/clangd')
      return l:prefix . '/bin/clangd'
    endif
  endif
  return ''
endfunction

if !exists('s:clangd')
  let s:clangd = s:FindClangd()
endif
if !empty(s:clangd)
  let g:ale_c_clangd_executable = get(g:, 'ale_c_clangd_executable', s:clangd)
  let g:ale_cpp_clangd_executable = get(g:, 'ale_cpp_clangd_executable', s:clangd)
endif

" ALE only starts clangd once it finds a project root (compile_commands.json,
" .git, Makefile, CMakeLists.txt, configure).  Without one it silently shows
" nothing, so fall back to the file's own directory.
function! s:ClangdRoot(buffer) abort
  let l:root = ale#c#FindProjectRoot(a:buffer)
  return empty(l:root) ? fnamemodify(bufname(a:buffer), ':p:h') : l:root
endfunction
" tsserver normally starts only under a tsconfig.json.  Also accept
" jsconfig.json or package.json, then the file's directory, so loose scripts
" get gd/gr/K too.
function! s:TsserverRoot(buffer) abort
  for l:name in ['tsconfig.json', 'jsconfig.json', 'package.json']
    let l:file = ale#path#FindNearestFile(a:buffer, l:name)
    if !empty(l:file)
      return fnamemodify(l:file, ':h')
    endif
  endfor
  return fnamemodify(bufname(a:buffer), ':p:h')
endfunction

" bash-language-server: the git root, else the file's directory.  Never $HOME
" or /: the server would search all of it for scripts in the background.
function! s:BashLsRoot(buffer) abort
  let l:git = ale#path#FindNearestDirectory(a:buffer, '.git')
  let l:root = !empty(l:git) ? fnamemodify(l:git, ':h:h')
        \ : fnamemodify(bufname(a:buffer), ':p:h')
  return index([expand('~'), '/'], l:root) >= 0 ? '' : l:root
endfunction

" jdtls: the Gradle, Maven, or Ant root, else the file's directory (jdtls
" handles loose .java files).
function! s:JavaRoot(buffer) abort
  let l:root = ale#java#FindProjectRoot(a:buffer)
  return empty(l:root) ? fnamemodify(bufname(a:buffer), ':p:h') : l:root
endfunction

" sourcekit-lsp: ALE starts it only under a Package.swift.  Also accept the
" buildServer.json that xcode-build-server writes for an Xcode project, then
" the file's directory, so app projects and loose .swift files work too.
function! s:SwiftRoot(buffer) abort
  for l:name in ['Package.swift', 'buildServer.json']
    let l:file = ale#path#FindNearestFile(a:buffer, l:name)
    if !empty(l:file)
      return fnamemodify(l:file, ':h')
    endif
  endfor
  return fnamemodify(bufname(a:buffer), ':p:h')
endfunction

let g:ale_root = extend(get(g:, 'ale_root', {}), {
      \ 'clangd': function('s:ClangdRoot'),
      \ 'tsserver': function('s:TsserverRoot'),
      \ 'language_server': function('s:BashLsRoot'),
      \ 'eclipselsp': function('s:JavaRoot'),
      \ 'sourcekitlsp': function('s:SwiftRoot'),
      \ }, 'keep')

" clangd reports only the first missing header in the #include block at the
" top of a file: clang treats a missing header as fatal and reports nothing
" more in that pass.  In projects that give clangd their settings
" (compile_commands.json, compile_flags.txt, or .clangd), ask it which
" includes it resolved after its results arrive and mark every other one, as
" VS Code does.  Elsewhere any include that needs an include path would look
" missing, so clangd's own report is left as it is.  Includes inside #if
" blocks are left alone: an inactive include looks the same as a missing one.
" So are includes inside /* */ comments, which clangd ignores.

" a:lines with the text of /* */ comments replaced by spaces, so columns
" stay the same.  // comments and string or character literals are skipped
" over, so a /* inside one doesn't start a comment.
function! s:BlankComments(lines) abort
  let l:in_comment = 0
  let l:result = []
  for l:line in a:lines
    let l:i = 0
    while l:i < len(l:line)
      if l:in_comment
        let l:from = l:i
      else
        let l:i = match(l:line, '/[*/]\|["'']', l:i)
        if l:i < 0 || l:line[l:i : l:i + 1] is# '//'
          break
        elseif l:line[l:i] isnot# '/'
          let l:q = l:line[l:i]
          let l:end = matchend(l:line, l:q . '\%(\\.\|[^\\' . l:q . ']\)*' . l:q, l:i)
          let l:i = l:end < 0 ? len(l:line) : l:end
          continue
        endif
        let l:from = l:i + 2
      endif
      let l:end = matchend(l:line, '\*/', l:from)
      let l:stop = l:end < 0 ? len(l:line) : l:end
      let l:line = strpart(l:line, 0, l:i) . repeat(' ', l:stop - l:i) . strpart(l:line, l:stop)
      let l:in_comment = l:end < 0
      let l:i = l:stop
    endwhile
    call add(l:result, l:line)
  endfor
  return l:result
endfunction

" {lnum: [col, end_col, name]} for each #include outside #if blocks and
" comments.  An include guard (#ifndef X, then #define X) doesn't count as a
" block.
function! s:IncludeLines(buffer) abort
  let l:lines = getbufline(a:buffer, 1, '$')
  " Nothing after the last #include matters.
  let l:after_last = match(reverse(copy(l:lines)), '^\s*#\s*include')
  if l:after_last < 0
    return {}
  endif
  let l:lines = s:BlankComments(l:lines[: -1 - l:after_last])
  let l:blocks = []
  let l:includes = {}
  for l:lnum in range(1, len(l:lines))
    let l:line = l:lines[l:lnum - 1]
    if l:line !~# '^\s*#'
      continue
    elseif l:line =~# '^\s*#\s*if\(n\=def\)\=\>'
      let l:guard = matchstr(l:line, '^\s*#\s*ifndef\s\+\zs\w\+')
      call add(l:blocks, empty(l:blocks) && !empty(l:guard)
            \ && get(l:lines, l:lnum, '') =~# '^\s*#\s*define\s\+' . l:guard . '\>'
            \ ? 'guard' : 'if')
    elseif l:line =~# '^\s*#\s*endif\>'
      if !empty(l:blocks)
        call remove(l:blocks, -1)
      endif
    elseif index(l:blocks, 'if') < 0 && l:line =~# '^\s*#\s*include\s*[<"]'
      let l:col = match(l:line, '[<"]') + 1
      let l:name = matchstr(l:line, '[^>"]*', l:col)
      let l:includes[l:lnum] = [l:col, l:col + len(l:name) + 1, l:name]
    endif
  endfor
  return l:includes
endfunction

function! s:ShowIncludes(buffer, tick, response) abort
  if !bufexists(a:buffer) || getbufvar(a:buffer, 'changedtick') != a:tick
        \ || type(get(a:response, 'result')) != v:t_list
    return
  endif
  " Lines whose include clangd resolved, or already reported itself.
  let l:skip = {}
  for l:link in a:response.result
    let l:skip[l:link.range.start.line + 1] = 1
  endfor
  for l:item in ale#engine#GetLoclist(a:buffer)
    if l:item.linter_name is# 'clangd' && (get(l:item, 'code', '') is# 'pp_file_not_found'
          \ || l:item.text =~# 'file not found')
      let l:skip[l:item.lnum] = 1
    endif
  endfor
  let l:loclist = []
  for [l:lnum, l:include] in items(s:IncludeLines(a:buffer))
    if !has_key(l:skip, l:lnum)
      call add(l:loclist, {'lnum': str2nr(l:lnum), 'col': l:include[0],
            \ 'end_col': l:include[1], 'type': 'E',
            \ 'text': printf("'%s' file not found", l:include[2])})
    endif
  endfor
  call ale#other_source#ShowResults(a:buffer, 'includes', l:loclist)
endfunction

function! s:HasClangdConfig(buffer) abort
  return !empty(ale#c#FindCompileCommands(a:buffer)[1])
        \ || !empty(ale#path#FindNearestFile(a:buffer, 'compile_flags.txt'))
        \ || !empty(ale#path#FindNearestFile(a:buffer, '.clangd'))
endfunction

" Remove the marks from a buffer that no longer gets the check, e.g. after
" clangd is turned off for it or its compile_flags.txt is deleted.
function! s:ClearIncludes(buffer) abort
  if !empty(filter(copy(ale#engine#GetLoclist(a:buffer)), 'v:val.linter_name is# "includes"'))
    call ale#other_source#ShowResults(a:buffer, 'includes', [])
  endif
endfunction

function! s:CheckIncludes(buffer, clangd) abort
  if !a:clangd || getbufvar(a:buffer, '&filetype') !~# '^c\(pp\)\=$'
        \ || !s:HasClangdConfig(a:buffer)
    call s:ClearIncludes(a:buffer)
    return
  endif
  try
    call ale#lsp_linter#SendRequest(a:buffer, 'clangd',
          \ [0, 'textDocument/documentLink',
          \  {'textDocument': {'uri': ale#util#ToURI(expand('#' . a:buffer . ':p'))}}],
          \ function('s:ShowIncludes', [a:buffer, getbufvar(a:buffer, 'changedtick')]))
  catch
    " clangd isn't a linter for this buffer.
  endtry
endfunction

" ALELintPost doesn't say which buffer ALE finished checking; it runs in
" whichever buffer is current by then.  So note each buffer as ALE starts
" checking it (ALEWantResults names it) and ask about it once ALE is done.
" Showing the marks fires ALELintPost again, but starts no check, so clangd
" isn't asked a second time.
let s:checking = get(s:, 'checking', {})

" Note whether ALE checks the buffer with clangd, so a server turned off
" with b:ale_linters, g:ale_linters_ignore, or g:ale_disable_lsp isn't
" started, and its old marks are cleared.  Pick the linters now, as ALE just
" did: it reads b:ale_linters from the current buffer, which may be another
" one by the time it's done.
function! s:LintStarting(buffer) abort
  let l:filetype = getbufvar(a:buffer, '&filetype')
  let l:linters = ale#engine#ignore#Exclude(l:filetype, ale#linter#Get(l:filetype),
        \ ale#Var(a:buffer, 'linters_ignore'), ale#Var(a:buffer, 'disable_lsp'))
  let s:checking[a:buffer] = index(map(l:linters, 'v:val.name'), 'clangd') >= 0
endfunction

" Clearing marks fires ALELintPost from inside this loop, so skip buffers a
" nested call has already handled.
function! s:CheckFinished() abort
  for l:buffer in keys(s:checking)
    if has_key(s:checking, l:buffer) && !ale#engine#IsCheckingBuffer(str2nr(l:buffer))
      call s:CheckIncludes(str2nr(l:buffer), remove(s:checking, l:buffer))
    endif
  endfor
endfunction

augroup vimrc_clangd_includes
  autocmd!
  autocmd User ALEWantResults call s:LintStarting(g:ale_want_results_buffer)
  autocmd User ALELintPost call s:CheckFinished()
augroup END

" auto-pairs: keep pair insertion, skipping, Backspace, and Enter, but not
" the extra keys it would take over in terminal Vim:
"   <C-h> is the Ctrl-Backspace mapping above.
"   Meta keys arrive as 8-bit characters (<M-e> is 'å', <M-)> is '©'), so its
"   Meta shortcuts would swallow those characters while typing.
let g:AutoPairsMapCh = 0
let g:AutoPairsShortcutToggle = ''
let g:AutoPairsShortcutFastWrap = ''
let g:AutoPairsShortcutJump = ''
let g:AutoPairsShortcutBackInsert = ''
let g:AutoPairsMoveCharacter = ''
" Typing a closer skips only an existing closer on the same line.
let g:AutoPairsMultilineClose = 0
" Enter is mapped with the completion keys below, which call auto-pairs.
let g:AutoPairsMapCR = 0

if !empty(globpath(&runtimepath, 'autoload/plug.vim'))
  call plug#begin('~/.vim/plugged')
  Plug 'dense-analysis/ale', { 'tag': 'v4.0.0' }
  Plug 'jiangmiao/auto-pairs', { 'commit': '39f06b873a8449af8ff6a3eee716d3da14d63a76' }
  call plug#end()
endif

" ---------- Reset inherited colors ----------
syntax enable
highlight clear
if exists('syntax_on')
  syntax reset
endif

" ---------- Editor interface ----------
" Pure black (#000000) behind everything, rather than the theme's #0E0E0E.
if get(g:, 'amoled_black_shiny_pink_normal', 1)
  highlight Normal guifg=#FF478D guibg=#000000 gui=NONE ctermfg=204 ctermbg=16  cterm=NONE
else
  highlight Normal guifg=#EEEEEE guibg=#000000 gui=NONE ctermfg=255 ctermbg=16  cterm=NONE
endif

highlight Cursor       guifg=#000000 guibg=#FFFFFF gui=NONE ctermfg=16  ctermbg=15  cterm=NONE
highlight CursorLine   guifg=NONE    guibg=#343434 gui=NONE ctermfg=NONE ctermbg=236 cterm=NONE
highlight CursorColumn guifg=NONE    guibg=#242424 gui=NONE ctermfg=NONE ctermbg=235 cterm=NONE
" The theme's line numbers (#343434, 1.5:1 on #0E0E0E) vanish on dimmer
" screens such as a Raspberry Pi monitor.  Same gray, lifted to ~7:1; the
" current line's number uses the theme's #EEEEEE source color (~11:1).
highlight LineNr       guifg=#9E9E9E guibg=#000000 gui=NONE ctermfg=247 ctermbg=16  cterm=NONE
highlight CursorLineNr guifg=#EEEEEE guibg=#343434 gui=bold ctermfg=255 ctermbg=236 cterm=bold
highlight SignColumn   guifg=#6160A4 guibg=#000000 gui=NONE ctermfg=61  ctermbg=16  cterm=NONE
highlight FoldColumn   guifg=#6160A4 guibg=#000000 gui=NONE ctermfg=61  ctermbg=16  cterm=NONE
highlight Folded       guifg=#999999 guibg=#000000 gui=italic ctermfg=246 ctermbg=16  cterm=italic
highlight ColorColumn  guifg=NONE    guibg=#242424 gui=NONE ctermfg=NONE ctermbg=235 cterm=NONE
" #3793E033 composited over #0E0E0E, since Vim does not accept alpha here.
highlight Visual       guifg=NONE    guibg=#162938 gui=NONE ctermfg=NONE ctermbg=235 cterm=NONE
highlight VisualNOS    guifg=NONE    guibg=#242424 gui=NONE ctermfg=NONE ctermbg=235 cterm=NONE
highlight Search       guifg=#000000 guibg=#FFB638 gui=NONE ctermfg=16  ctermbg=215 cterm=NONE
highlight IncSearch    guifg=#000000 guibg=#FF478D gui=bold ctermfg=16  ctermbg=204 cterm=bold
highlight MatchParen   guifg=#FFFFFF guibg=#343434 gui=bold ctermfg=15  ctermbg=236 cterm=bold
highlight Pmenu        guifg=#999999 guibg=#000000 gui=NONE ctermfg=246 ctermbg=16  cterm=NONE
highlight PmenuSel     guifg=#FFFFFF guibg=#343434 gui=bold ctermfg=15  ctermbg=236 cterm=bold
highlight PmenuSbar    guifg=NONE    guibg=#242424 gui=NONE ctermfg=NONE ctermbg=235 cterm=NONE
highlight PmenuThumb   guifg=NONE    guibg=#757575 gui=NONE ctermfg=NONE ctermbg=243 cterm=NONE
highlight StatusLine   guifg=#FFFFFF guibg=#343434 gui=bold ctermfg=15  ctermbg=236 cterm=bold
highlight StatusLineNC guifg=#757575 guibg=#242424 gui=NONE ctermfg=243 ctermbg=235 cterm=NONE
highlight TabLine      guifg=#757575 guibg=#000000 gui=NONE ctermfg=243 ctermbg=16  cterm=NONE
highlight TabLineSel   guifg=#FFFFFF guibg=#000000 gui=bold ctermfg=15  ctermbg=16  cterm=bold
highlight TabLineFill  guifg=#343434 guibg=#000000 gui=NONE ctermfg=236 ctermbg=16  cterm=NONE
highlight VertSplit    guifg=#343434 guibg=#000000 gui=NONE ctermfg=236 ctermbg=16  cterm=NONE
highlight NonText      guifg=#343434 guibg=#000000 gui=NONE ctermfg=236 ctermbg=16  cterm=NONE
" 'listchars' whitespace, in the theme's editorWhitespace color.
highlight SpecialKey   guifg=#242424 guibg=NONE    gui=NONE ctermfg=235 ctermbg=NONE cterm=NONE
highlight EndOfBuffer  guifg=#000000 guibg=#000000 gui=NONE ctermfg=16  ctermbg=16  cterm=NONE
highlight Directory    guifg=#6CC7F6 guibg=NONE    gui=NONE ctermfg=81  ctermbg=NONE cterm=NONE
highlight WildMenu     guifg=#FFFFFF guibg=#343434 gui=bold ctermfg=15  ctermbg=236 cterm=bold
highlight Conceal      guifg=#757575 guibg=NONE    gui=NONE ctermfg=243 ctermbg=NONE cterm=NONE
highlight MoreMsg      guifg=#5BC266 guibg=NONE    gui=bold ctermfg=71  ctermbg=NONE cterm=bold
highlight Question     guifg=#5BC266 guibg=NONE    gui=bold ctermfg=71  ctermbg=NONE cterm=bold
highlight ToolbarLine  guifg=NONE    guibg=#242424 gui=NONE ctermfg=NONE ctermbg=235 cterm=NONE
highlight ToolbarButton guifg=#FFFFFF guibg=#343434 gui=bold ctermfg=15 ctermbg=236 cterm=bold
highlight! link StatusLineTerm   StatusLine
highlight! link StatusLineTermNC StatusLineNC

highlight DiffAdd    guifg=#5BC266 guibg=#000000 gui=NONE ctermfg=71  ctermbg=16  cterm=NONE
highlight DiffDelete guifg=#E1270E guibg=#000000 gui=NONE ctermfg=160 ctermbg=16  cterm=NONE
highlight DiffChange guifg=#FBCC43 guibg=#000000 gui=NONE ctermfg=221 ctermbg=16  cterm=NONE
highlight DiffText   guifg=#FFFFFF guibg=#343434 gui=bold ctermfg=15  ctermbg=236 cterm=bold
" Lines added, changed, or removed in diff and git syntax (Vim 9.1).
highlight Added      guifg=#5BC266 guibg=NONE    gui=NONE ctermfg=71  ctermbg=NONE cterm=NONE
highlight Changed    guifg=#FBCC43 guibg=NONE    gui=NONE ctermfg=221 ctermbg=NONE cterm=NONE
highlight Removed    guifg=#E1270E guibg=NONE    gui=NONE ctermfg=160 ctermbg=NONE cterm=NONE

" Spelling undercurls in the theme's terminal red, blue, magenta, and cyan.
highlight SpellBad   guifg=NONE guibg=NONE gui=undercurl guisp=#E1270E ctermfg=NONE ctermbg=NONE cterm=underline
highlight SpellCap   guifg=NONE guibg=NONE gui=undercurl guisp=#535BCF ctermfg=NONE ctermbg=NONE cterm=underline
highlight SpellRare  guifg=NONE guibg=NONE gui=undercurl guisp=#BF5AF2 ctermfg=NONE ctermbg=NONE cterm=underline
highlight SpellLocal guifg=NONE guibg=NONE gui=undercurl guisp=#6CC7F6 ctermfg=NONE ctermbg=NONE cterm=underline

" ---------- Exact syntax palette ----------
" The theme's comment is #6160A4AA (opaque #454572 over #0E0E0E), which is
" too dim to read.  Same indigo hue, lifted to ~5:1 contrast on #0E0E0E.
highlight VSComment     guifg=#7F7EC0 guibg=NONE gui=italic ctermfg=103 ctermbg=NONE cterm=italic
highlight VSKeyword     guifg=#FFB638 guibg=NONE gui=NONE   ctermfg=215 ctermbg=NONE cterm=NONE
highlight VSVariable    guifg=#FF478D guibg=NONE gui=NONE   ctermfg=204 ctermbg=NONE cterm=NONE
highlight VSFunction    guifg=#28A9FF guibg=NONE gui=NONE   ctermfg=39  ctermbg=NONE cterm=NONE
highlight VSStorage     guifg=#14E5D4 guibg=NONE gui=italic ctermfg=44  ctermbg=NONE cterm=italic
highlight VSString      guifg=#42DD76 guibg=NONE gui=NONE   ctermfg=78  ctermbg=NONE cterm=NONE
highlight VSType        guifg=#A95EFF guibg=NONE gui=NONE   ctermfg=135 ctermbg=NONE cterm=NONE
highlight VSNumber      guifg=#FF7135 guibg=NONE gui=NONE   ctermfg=203 ctermbg=NONE cterm=NONE
highlight VSSelf        guifg=#FF7135 guibg=NONE gui=italic ctermfg=203 ctermbg=NONE cterm=italic
highlight VSDecorator   guifg=#E66DFF guibg=NONE gui=NONE   ctermfg=171 ctermbg=NONE cterm=NONE
highlight VSConstant    guifg=#D62C2C guibg=NONE gui=NONE   ctermfg=160 ctermbg=NONE cterm=NONE
highlight VSPunctuation guifg=#6160A4 guibg=NONE gui=NONE   ctermfg=61  ctermbg=NONE cterm=NONE
highlight VSSource      guifg=#EEEEEE guibg=NONE gui=NONE   ctermfg=255 ctermbg=NONE cterm=NONE
highlight VSTodo        guifg=#FFB638 guibg=NONE gui=bold   ctermfg=215 ctermbg=NONE cterm=bold
highlight VSError       guifg=#E1270E guibg=#000000 gui=bold ctermfg=160 ctermbg=16  cterm=bold
highlight VSWarning     guifg=#FF453A guibg=#000000 gui=bold ctermfg=203 ctermbg=16  cterm=bold
" VS Code carries the theme's italic `storage` style into storage.modifier
" and storage.type scopes that set only a color: modifiers (static, const,
" public, override) are italic orange, keyword types (int, struct,
" template) italic purple.
highlight VSModifier    guifg=#FFB638 guibg=NONE gui=italic ctermfg=215 ctermbg=NONE cterm=italic
highlight VSTypeKeyword guifg=#A95EFF guibg=NONE gui=italic ctermfg=135 ctermbg=NONE cterm=italic
" Java types and annotations are blue italic in VS Code: the theme's
" `meta.class storage.type` rule, meant for JavaScript, matches them too.
highlight VSJavaType    guifg=#28A9FF guibg=NONE gui=italic ctermfg=39  ctermbg=NONE cterm=italic
" A docstring's quotes keep the string color but take its italic.
highlight VSStringItalic guifg=#42DD76 guibg=NONE gui=italic ctermfg=78 ctermbg=NONE cterm=italic
" For syntax groups that should show as plain text.  Linking them to NONE
" would let a syntax file's `hi def link` take over again.
highlight VSPlain       guifg=NONE    guibg=NONE gui=NONE   ctermfg=NONE ctermbg=NONE cterm=NONE

" Markdown has a `text.html.markdown` root scope, so ordinary prose uses the
" editor foreground rather than the pink variable foreground used for code.
highlight VSMarkdownText       guifg=#999999 guibg=#000000 gui=NONE        ctermfg=246 ctermbg=16   cterm=NONE
highlight VSMarkdownHeading    guifg=#FFB638 guibg=NONE    gui=NONE        ctermfg=215 ctermbg=NONE cterm=NONE
highlight VSMarkdownLink       guifg=#28A9FF guibg=NONE    gui=NONE        ctermfg=39  ctermbg=NONE cterm=NONE
highlight VSMarkdownBold       guifg=#28A9FF guibg=NONE    gui=bold        ctermfg=39  ctermbg=NONE cterm=bold
highlight VSMarkdownItalic     guifg=#28A9FF guibg=NONE    gui=italic      ctermfg=39  ctermbg=NONE cterm=italic
highlight VSMarkdownBoldItalic guifg=#28A9FF guibg=NONE    gui=bold,italic ctermfg=39  ctermbg=NONE cterm=bold,italic
highlight VSMarkdownQuote      guifg=#28A9FF guibg=NONE    gui=italic      ctermfg=39  ctermbg=NONE cterm=italic
highlight VSMarkdownCode       guifg=#A95EFF guibg=NONE    gui=NONE        ctermfg=135 ctermbg=NONE cterm=NONE
highlight VSMarkdownStrike     guifg=#999999 guibg=NONE    gui=strikethrough ctermfg=246 ctermbg=NONE cterm=strikethrough
highlight VSMarkdownHtmlAttr   guifg=#FFB638 guibg=NONE    gui=italic      ctermfg=215 ctermbg=NONE cterm=italic

function! s:VSLink(target, groups) abort
  for l:group in split(a:groups)
    execute 'highlight! link ' . l:group . ' ' . a:target
  endfor
endfunction

" Standard groups shared by Vim's syntax files.
call s:VSLink('VSComment',     'Comment SpecialComment')
call s:VSLink('VSKeyword',     'Statement Conditional Repeat Keyword Exception Label')
call s:VSLink('VSModifier',    'StorageClass')
call s:VSLink('VSType',        'Type Typedef Title')
call s:VSLink('VSTypeKeyword', 'Structure')
call s:VSLink('VSFunction',    'Function Underlined')
call s:VSLink('VSVariable',    'Identifier')
call s:VSLink('VSString',      'String Character')
" Escapes and format specifiers: VS Code's constant.character.escape and
" constant.other.placeholder, red.  Vim's default here is #FFA500.
call s:VSLink('VSConstant',    'Constant Boolean Special SpecialChar Debug')
call s:VSLink('VSNumber',      'Number Float')
call s:VSLink('VSStorage',     'PreProc Include PreCondit Define Macro Tag')
call s:VSLink('VSPunctuation', 'Operator Delimiter')
call s:VSLink('VSTodo',        'Todo')
call s:VSLink('VSError',       'Error ErrorMsg')
call s:VSLink('VSWarning',     'WarningMsg')

" C and C++.  Types like wchar_t and FILE are upright; built-in types (int,
" size_t, uint8_t), struct/union, template/typename/namespace, and access
" specifiers are italic.  typedef, enum, class, using, and operator are
" storage.  User labels have no color of their own in VS Code.
call s:VSLink('VSType',        'cType cppType')
call s:VSLink('VSTypeKeyword', 'VscCTypeKeyword cStructure cppStructure cppAccess VscCppFinal')
call s:VSLink('VSStorage',     'cTypedef VscCStorage')
call s:VSLink('VSKeyword',     'cStatement cConditional cRepeat cLabel cppStatement cppExceptions cppModule VscCDirective VscCCompare')
call s:VSLink('VSModifier',    'cStorageClass cppStorageClass cppModifier VscCModifier')
call s:VSLink('VSFunction',    'cFunction cFunctionPointer VscCMacroName VscCScope')
call s:VSLink('VSSelf',        'VscCppThis')
call s:VSLink('VSSource',      'cUserLabel')
call s:VSLink('VSPunctuation', 'cOperator cppOperator cppCast cppRawStringDelimiter VscCPunct VscCHash VscCppDelete')
" Preprocessor lines: `#` is punctuation and the directive a keyword (see
" s:VscCSyntax()); the rest of the line is colored like code.
call s:VSLink('VSPlain',       'cInclude cDefine cPreProc cPreCondit cPreConditMatch')

" The types VS Code's C grammar calls built in (storage.type.built-in), which
" take the italic `storage` style.  Other types, like wchar_t and FILE, don't.
let s:c_builtin_types = split(
      \ 'int long short char void signed unsigned float double _Bool bool _Complex _Imaginary'
      \ . ' size_t ssize_t off_t clock_t time_t div_t memory_order'
      \ . ' intptr_t uintptr_t intmax_t uintmax_t u_char u_short u_int u_long u_quad_t uint ushort'
      \ . ' quad_t blkcnt_t blksize_t caddr_t daddr_t dev_t fixpt_t gid_t id_t in_addr_t in_port_t'
      \ . ' ino_t key_t mode_t nlink_t pid_t qaddr_t segsz_t suseconds_t swblk_t uid_t useconds_t'
      \ . ' pthread_t pthread_attr_t pthread_cond_t pthread_condattr_t pthread_key_t'
      \ . ' pthread_mutex_t pthread_mutexattr_t pthread_once_t pthread_rwlock_t pthread_rwlockattr_t'
      \ . ' atomic_bool atomic_char atomic_schar atomic_uchar atomic_short atomic_ushort atomic_int'
      \ . ' atomic_uint atomic_long atomic_ulong atomic_llong atomic_ullong atomic_char16_t'
      \ . ' atomic_char32_t atomic_wchar_t atomic_intptr_t atomic_uintptr_t atomic_size_t'
      \ . ' atomic_ptrdiff_t atomic_intmax_t atomic_uintmax_t')
for s:bits in [8, 16, 32, 64]
  for s:sign in ['int', 'uint']
    call extend(s:c_builtin_types, [s:sign . s:bits . '_t',
          \ s:sign . '_least' . s:bits . '_t', s:sign . '_fast' . s:bits . '_t',
          \ 'atomic_' . s:sign . '_least' . s:bits . '_t', 'atomic_' . s:sign . '_fast' . s:bits . '_t'])
  endfor
endfor

function! s:VscCSyntax() abort
  execute 'syntax keyword VscCTypeKeyword' join(s:c_builtin_types)
  syntax keyword VscCStorage enum
  if &filetype ==# 'cpp'
    syntax keyword VscCTypeKeyword auto
    syntax keyword VscCStorage class using operator
    syntax keyword VscCppFinal final
    syntax keyword VscCModifier noexcept
    syntax keyword VscCppThis this
    syntax keyword VscCppDelete delete
    " The std in std::vector.
    syntax match VscCScope /\<\h\w*\ze\s*::/
  endif

  " Look-behinds, not \zs: these start after the # match ends.
  syntax match VscCHash /^\s*\zs\%(%:\|#\)/
        \ contained containedin=cInclude,cDefine,cPreProc,cPreCondit,cPreConditMatch
  syntax match VscCDirective /\%(^\s*\%(%:\|#\)\s*\)\@<=\a\+/
        \ contained containedin=cInclude,cDefine,cPreProc,cPreCondit,cPreConditMatch
  syntax match VscCMacroName /\%(^\s*\%(%:\|#\)\s*\%(define\|undef\|ifdef\|ifndef\)\s\+\)\@<=\h\w*/
        \ contained containedin=cDefine,cPreCondit

  " Punctuation and operators, which c.vim leaves uncolored; comparisons are
  " keyword-colored.  A / before / or * starts a comment, and a . before a
  " digit belongs to a number.  In C++ a bare < or > is a template bracket
  " unless it's spaced like a comparison.
  syntax match VscCPunct "[;,()\[\]?:~^|&*%+=!<>-]\|\.\d\@!\|/[/*]\@!"
  if &filetype ==# 'cpp'
    syntax match VscCCompare "\s\@<=[<>]\ze\s\|[-<>]\@<![<>]=\|[=!]="
  else
    syntax match VscCCompare "[-<>]\@<![<>][<>]\@!=\=\|[=!]="
  endif
  " c.vim's block region again, so braces still fold, with colored braces.
  syntax region cBlock matchgroup=VscCPunct start="{" end="}" transparent fold
endfunction

augroup amoled_black_shiny_c
  autocmd!
  autocmd FileType c,cpp call <SID>VscCSyntax()
augroup END

" Python.  and/or/not/is/in are operators, except the `in` of a for loop.
call s:VSLink('VSKeyword',     'pythonStatement pythonConditional pythonRepeat pythonException pythonInclude pythonAsync VscPyForIn VscPyCompare')
call s:VSLink('VSStorage',     'VscPyStorage')
call s:VSLink('VSModifier',    'VscPyModifier')
call s:VSLink('VSType',        'pythonClass pythonType pythonExceptions VscPyType')
call s:VSLink('VSFunction',    'pythonFunction pythonBuiltin VscPyCall')
call s:VSLink('VSConstant',    'VscPyConstant VscPyCaps')
call s:VSLink('VSDecorator',   'pythonDecorator pythonDecoratorName')
call s:VSLink('VSSelf',        'pythonClassVar')
call s:VSLink('VSVariable',    'pythonAttribute VscPyCls')
call s:VSLink('VSPunctuation', 'pythonOperator VscPyPunct')
call s:VSLink('VSComment',     'VscPyDocstring')
call s:VSLink('VSStringItalic', 'VscPyDocQuote')

function! s:VscPythonSyntax() abort
  " def, class, lambda, and async are storage; global and nonlocal are
  " modifiers; True/False/None are constants; and the builtin types (int,
  " str, super) are types, not functions.
  syntax keyword VscPyStorage def nextgroup=pythonFunction skipwhite
  syntax keyword VscPyStorage class nextgroup=pythonClass skipwhite
  syntax keyword VscPyStorage lambda async
  syntax keyword VscPyModifier global nonlocal
  syntax keyword VscPyConstant True False None
  " Only self is self-colored; cls is an ordinary variable.
  syntax keyword VscPyCls cls
  syntax keyword VscPyType bool bytearray bytes classmethod complex dict float frozenset
        \ int list object property set slice staticmethod str tuple type super
  " As in VS Code's grammar: a name starting with two capitals is a constant,
  " and a name followed by ( is a call.
  syntax match VscPyCaps /\<_*\u[_0-9]*\u[[:upper:][:digit:]]*\%(_\w*\)\=\>/
  syntax match VscPyCall /\<\h\w*\ze\s*(/
  " Punctuation and operators; comparisons are keyword-colored.  @ starts a
  " decorator and is left alone.  A . before a name starts an attribute.
  syntax match VscPyPunct "[()\[\]{},:;=+*/%&|^~!<>-]\|\.\%(\h\|\d\)\@!"
  syntax match VscPyCompare "[-<>]\@<![<>][<>]\@!=\=\|[=!]="
  syntax match VscPyPunct /\./ contained containedin=pythonAttribute
  " The attribute rule again, so builtin names after a dot stay attributes.
  syntax match pythonAttribute /\.\h\w*/hs=s+1 transparent contains=ALLBUT,pythonBuiltin,
        \pythonClass,pythonFunction,pythonType,pythonAsync,VscPyStorage,VscPyModifier,VscPyConstant,VscPyType,VscPyCls
  syntax keyword VscPyForIn in contained
  syntax match VscPyForTarget /\%(\<for\)\@<=\s[^:]\{-}\<in\>/ transparent contains=VscPyForIn,VscPyPunct
  " A triple-quoted string that starts a line is a docstring.
  syntax region VscPyDocstring matchgroup=VscPyDocQuote start=/^\s*\zs[rR]\=\z('''\|"""\)/ end=/\z1/
        \ keepend contains=pythonEscape,pythonUnicodeEscape,@Spell
endfunction

augroup amoled_black_shiny_python
  autocmd!
  autocmd FileType python call <SID>VscPythonSyntax()
augroup END

" Java.  Types and annotations are blue italic (see VSJavaType); `this` is
" self-colored and `super` a variable; extends in <T extends X> a modifier.
" Method and constructor names are blue where they are called or declared;
" package and import paths are italic orange, and the lambda -> too.
call s:VSLink('VSKeyword',     'javaBranch javaConditional javaRepeat javaExceptions javaAssert javaStatement VscJavaNew VscJavaCompare VscJavaDefault')
call s:VSLink('VSModifier',    'javaStorageClass javaMethodDecl javaClassDecl javaScopeDecl javaConceptKind javaWildcardBound VscJavaImportStatic VscJavaPath VscJavaArrow')
call s:VSLink('VSJavaType',    'javaType javaC_ javaI_ javaR_ javaE_ javaX_ javaLangObject javaGenericsC1 javaGenericsC2 javaAnnotation javaAnnotationStart')
call s:VSLink('VSFunction',    'VscJavaCall')
call s:VSLink('VSVariable',    'javaTypedef javaDocParam VscJavaPathStar')
call s:VSLink('VSSelf',        'VscJavaThis')
call s:VSLink('VSStorage',     'javaExternal javaDocParamTag javaDocReturnTag javaDocSeeTag javaDocThrowsTag VscJavaImport')
call s:VSLink('VSPunctuation', 'javaOperator javaParen javaParen1 javaParen2 javaBlockStart javaBlockOtherStart javaGenericsCX VscJavaPunct VscJavaPathDot')
call s:VSLink('VSConstant',    'javaConstant javaBoolean')
call s:VSLink('VSNumber',      'javaNumber')

function! s:VscJavaSyntax() abort
  syntax keyword VscJavaThis this
  syntax keyword VscJavaNew new
  " Punctuation and operators; comparisons and ? : :: are keyword-colored.
  " java.vim matches generics from their <, so a bare < or > counts only
  " when spaced like a comparison.
  syntax match VscJavaPunct "[;,~^|&*%+=!-]\|\.\d\@!\|/[/*]\@!"
  syntax match VscJavaCompare "\s\@<=[<>]\ze\s\|[-<>]\@<![<>]=\|[=!]=\|[?:]"
  " The : before an assert's message is an operator.
  syntax match VscJavaPunct "\%(\<assert\>[^;]*\)\@80<=:"
  syntax match VscJavaArrow "->"
  " java.vim's region for `default:` ends at the : or ->, which the matches
  " above take first, so it would run on and swallow a closing }.
  syntax match VscJavaDefault "\<default\>\%(\s*\%(:\|->\)\)\@="
  " A name before ( is a method or constructor, except a record's name and
  " ALL_CAPS enum constants.  Keywords (if, this, super) win over it.
  syntax match VscJavaCall "\<\%(\<record\s\+\)\@16<!\%(\u[[:upper:][:digit:]_]*\>\)\@!\K\k*\ze\s*("
  syntax match VscJavaCall "\%(\<new\s\+\)\@8<=\u[[:upper:][:digit:]_]*\ze\s*("
  " Package and import paths.  java.vim colors `import static` as one item;
  " split it so static is a modifier.
  syntax match VscJavaImport "\<import\>" nextgroup=VscJavaImportStatic,VscJavaPath skipwhite
  syntax keyword VscJavaImport package nextgroup=VscJavaPath skipwhite
  syntax keyword VscJavaImportStatic contained static nextgroup=VscJavaPath skipwhite
  syntax match VscJavaPath contained "\K\k*\%(\s*\.\s*\K\k*\)*\%(\s*\.\s*\*\)\=" contains=VscJavaPathDot,VscJavaPathStar
  syntax match VscJavaPathDot contained "\."
  syntax match VscJavaPathStar contained "\*"
endfunction

augroup amoled_black_shiny_java
  autocmd!
  autocmd FileType java call <SID>VscJavaSyntax()
augroup END

" Swift (groups from Vim's bundled swift.vim).
" var/let/func/init/get/class/enum and access levels are storage; struct,
" protocol, and extension italic types; static/override/mutating and
" attributes modifiers.  self and super are variables.
call s:VSLink('VSKeyword', 'swiftImport swiftKeyword swiftMultiwordKeyword swiftConstraint')
call s:VSLink('VSModifier', 'swiftDefinitionModifier swiftInOutKeyword swiftMutating swiftMultiwordTypeDefinition swiftAttribute')
call s:VSLink('VSStorage', 'swiftFuncKeyword swiftFuncKeywordGeneral swiftFuncDefinition swiftTypeAliasDefinition swiftVarDefinition swiftLabel VscSwiftStorage')
call s:VSLink('VSTypeKeyword', 'swiftTypeDefinition VscSwiftTypeDefinition')
call s:VSLink('VSType', 'swiftCoreTypes swiftType swiftTypePair swiftTypeAliasName swiftImportModule swiftImportComponent VscSwiftTypeName')
call s:VSLink('VSFunction', 'swiftTypeName')
call s:VSLink('VSVariable', 'swiftVarName swiftImplicitVarName swiftIdentifierKeyword')
call s:VSLink('VSPunctuation', 'swiftOperator swiftCastOp swiftNilOps swiftTypeAliasValue swiftTypeDeclaration swiftTypeParameters swiftParamDelim swiftInterpolation VscSwiftPunct')
call s:VSLink('VSConstant', 'swiftBoolean swiftNil')
call s:VSLink('VSNumber', 'swiftDecimal swiftHex swiftOct swiftBin swiftTupleIndexNumber')
call s:VSLink('VSKeyword', 'swiftPreproc')
call s:VSLink('VSStorage', 'swiftScope')

function! s:VscSwiftSyntax() abort
  " The name after a type keyword is a type.  swift.vim's swiftTypeName also
  " follows func, where it's a function name, so these get their own.
  syntax keyword VscSwiftStorage class enum skipwhite skipempty nextgroup=VscSwiftTypeName
  syntax keyword VscSwiftTypeDefinition struct protocol extension skipwhite skipempty nextgroup=VscSwiftTypeName
  " Not a keyword, though: in 'class func' or 'class override var' the class
  " is a modifier, and the word after it keeps its own color.
  syntax match VscSwiftTypeName /\<\%(\%(func\|var\|let\|subscript\|init\|deinit\|static\|final\|override\|required\|convenience\|private\|fileprivate\|internal\|public\|open\|mutating\|nonmutating\|dynamic\|lazy\|weak\|unowned\)\>\)\@![A-Za-z_][A-Za-z_0-9\.]*\>/ contained skipwhite skipempty nextgroup=swiftTypeParameters
  syntax keyword VscSwiftStorage private fileprivate internal public open weak unowned where
  " Parentheses and braces, which swift.vim leaves uncolored.  VS Code
  " leaves [ ] . , : uncolored in Swift too.
  syntax match VscSwiftPunct "[(){}]"
endfunction

augroup amoled_black_shiny_swift
  autocmd!
  autocmd FileType swift call <SID>VscSwiftSyntax()
augroup END

" Bash / POSIX shell.
" Builtins (echo, cd, test, set) and commands (rm, grep) are functions;
" return/break/continue keywords; local/export/readonly/declare/typeset
" modifiers; quotes part of their string.
call s:VSLink('VSKeyword', 'shConditional shRepeat shLoop VscShKeyword')
call s:VSLink('VSFunction', 'shStatement shSet bashStatement bashAdminStatement kshStatement shFunction shFunctionName shTouchCmd')
call s:VSLink('VSStorage', 'shFunctionKey')
call s:VSLink('VSModifier', 'VscShModifier')
call s:VSLink('VSTypeKeyword', 'VscShAlias')
call s:VSLink('VSString', 'shQuote')
call s:VSLink('VSVariable', 'shVariable shSetList shShellVariables shDeref shDerefSimple shDerefVar shPosnParm bashSpecialVariables')
call s:VSLink('VSNumber', 'shNumber')
call s:VSLink('VSPunctuation', 'shOperator shDerefOp shDerefDelim shRedir shSetListDelim shSubShRegion shExprRegion shBracketExprDelim shTestOpr')

function! s:VscShSyntax() abort
  syntax keyword VscShKeyword return break continue
  syntax keyword VscShModifier local export readonly declare typeset
  syntax keyword VscShAlias alias
  " Allow them wherever sh.vim allows its own statements.
  for l:cluster in ['shArithParenList', 'shCaseList', 'shCommandSubList',
        \ 'shFunctionList', 'shPPSLeftList', 'shSubShList']
    execute 'syntax cluster' l:cluster 'add=VscShKeyword,VscShModifier,VscShAlias'
  endfor
endfunction

augroup amoled_black_shiny_sh
  autocmd!
  autocmd FileType sh call <SID>VscShSyntax()
augroup END

" YAML (.yml and .yaml).  Vim leaves plain and block scalars unlinked by
" default; VS Code scopes both as strings, so color them green here too.
call s:VSLink('VSComment', 'yamlComment yamlTodo')
call s:VSLink('VSKeyword', 'yamlMappingKey yamlFlowMappingKey yamlBlockMappingKey yamlBlockScalarHeader yamlAnchor yamlAlias')
call s:VSLink('VSStorage', 'yamlDirectiveName yamlTAGDirective yamlYAMLDirective')
call s:VSLink('VSString', 'yamlString yamlFlowString yamlFlowStringDelimiter yamlPlainScalar yamlBlockString')
call s:VSLink('VSConstant', 'yamlConstant yamlNull yamlBool yamlEscape yamlSingleEscape')
call s:VSLink('VSNumber', 'yamlInteger yamlFloat yamlTimestamp yamlYAMLVersion VscYamlBlockScalarIndent')
call s:VSLink('VSTypeKeyword', 'yamlNodeTag yamlTagHandle yamlTagPrefix')
call s:VSLink('VSType', 'VscYamlAnchorName')
call s:VSLink('VSVariable', 'VscYamlAliasName')
call s:VSLink('VSPunctuation', 'yamlDirective yamlMappingKeyStart yamlMappingMerge yamlKeyValueDelimiter yamlFlowIndicator yamlFlowMappingKeyStart yamlFlowMappingMerge yamlFlowMappingDelimiter yamlBlockMappingKeyStart yamlBlockMappingMerge yamlBlockMappingDelimiter yamlBlockCollectionItemStart VscYamlAnchorDelimiter VscYamlAliasDelimiter')
call s:VSLink('VSSource', 'yamlDocumentStart yamlDocumentEnd yamlReservedDirective')

function! s:VscYamlSyntax() abort
  " Match VS Code's nested scopes for &anchors and *aliases: purple sigils,
  " purple anchor names, and pink alias names.
  syntax match VscYamlAnchorDelimiter /&/ contained containedin=yamlAnchor
  syntax match VscYamlAnchorName /\%(&\)\@<=[^[:space:]\[\]{},]\+/ contained containedin=yamlAnchor
  syntax match VscYamlAliasDelimiter /\*/ contained containedin=yamlAlias
  syntax match VscYamlAliasName /\%(\*\)\@<=[^[:space:]\[\]{},]\+/ contained containedin=yamlAlias

  " VS Code treats a block scalar's indentation digit as numeric while the
  " |/> marker and +/- chomping indicator remain keyword-colored.
  syntax match VscYamlBlockScalarIndent /[1-9]/ contained containedin=yamlBlockScalarHeader
endfunction

augroup amoled_black_shiny_yaml
  autocmd!
  autocmd BufRead,BufNewFile *.yml,*.yaml setfiletype yaml
  autocmd FileType yaml call <SID>VscYamlSyntax()
augroup END

" Markdown.  These correspond directly to the theme's markup.* scopes.
call s:VSLink('VSMarkdownHeading', 'markdownH1 markdownH2 markdownH3 markdownH4 markdownH5 markdownH6 markdownHeadingRule markdownHeadingDelimiter markdownH1Delimiter markdownH2Delimiter markdownH3Delimiter markdownH4Delimiter markdownH5Delimiter markdownH6Delimiter')
call s:VSLink('VSMarkdownLink', 'markdownUrl markdownAutomaticLink htmlLink')
call s:VSLink('VSString', 'markdownLinkText markdownUrlTitle')
call s:VSLink('VSConstant', 'markdownFootnote markdownFootnoteDefinition markdownIdDeclaration markdownId')
call s:VSLink('VSPunctuation', 'markdownLinkDelimiter markdownLinkTextDelimiter markdownIdDelimiter markdownUrlDelimiter markdownUrlTitleDelimiter markdownRule')
call s:VSLink('VSMarkdownLink', 'markdownListMarker markdownOrderedListMarker')
call s:VSLink('VSMarkdownLink', 'VscMarkdownUnorderedText')
call s:VSLink('VSMarkdownQuote', 'markdownBlockquote VscMarkdownQuoteText')
call s:VSLink('VSMarkdownBold', 'markdownBold markdownBoldDelimiter')
call s:VSLink('VSMarkdownItalic', 'markdownItalic markdownItalicDelimiter')
call s:VSLink('VSMarkdownBoldItalic', 'markdownBoldItalic markdownBoldItalicDelimiter')
call s:VSLink('VSMarkdownStrike', 'markdownStrike markdownStrikeDelimiter')
call s:VSLink('VSMarkdownCode', 'markdownCode markdownCodeBlock markdownCodeDelimiter')
call s:VSLink('VSConstant', 'markdownEscape')
call s:VSLink('VSError', 'markdownError')

" Embedded HTML in Markdown follows the same VS Code token rules.
call s:VSLink('VSFunction', 'htmlTag htmlEndTag htmlTagName htmlSpecialTagName htmlMathTagName htmlSvgTagName')
call s:VSLink('VSMarkdownHtmlAttr', 'htmlArg')
call s:VSLink('VSString', 'htmlString htmlValue')
call s:VSLink('VSComment', 'htmlComment htmlCommentNested')

" Fences with these language names use their normal code palette.  Bare and
" unknown fences remain VSMarkdownCode, matching the theme's raw-block rule.
call s:VSLink('VSVariable', 'markdownHighlight_c markdownHighlight_cpp markdownHighlight_java markdownHighlight_python markdownHighlight_swift markdownHighlight_sh markdownHighlight_asm')

function! s:VscMarkdownSyntax() abort
  " VS Code scopes the paragraph inside an unordered list as blue and the
  " contents of a blockquote as blue italic; Vim normally marks only their
  " punctuation.  Fill those two gaps while retaining inline formatting.
  syntax region VscMarkdownUnorderedText
        \ matchgroup=markdownListMarker
        \ start="^\s*[-*+]\s\+" end="$"
        \ oneline keepend contains=@markdownInline contained
  syntax region VscMarkdownQuoteText
        \ matchgroup=markdownBlockquote
        \ start="^\s*\%(>\s*\)\+" end="$"
        \ oneline keepend contains=@markdownInline contained
  syntax cluster markdownBlock add=VscMarkdownUnorderedText,VscMarkdownQuoteText
endfunction

" Vim has no buffer-local Normal highlight, but 'wincolor' provides the exact
" behavior needed here: gray prose in Markdown and pink identifiers in code.
function! s:VscMarkdownWindowColor() abort
  if !exists('+wincolor')
    return
  endif

  if &l:filetype ==# 'markdown'
    if !exists('w:vsc_saved_wincolor')
      let w:vsc_saved_wincolor = &l:wincolor
    endif
    let &l:wincolor = 'VSMarkdownText'
  elseif exists('w:vsc_saved_wincolor')
    let &l:wincolor = w:vsc_saved_wincolor
    unlet w:vsc_saved_wincolor
  endif
endfunction

augroup amoled_black_shiny_markdown
  autocmd!
  autocmd FileType markdown call <SID>VscMarkdownSyntax()
  autocmd FileType,BufEnter,BufWinEnter * call <SID>VscMarkdownWindowColor()
augroup END

" ---------- RISC-V / ARM / AArch64 assembly ----------
" Vim identifies all .s/.S files as `asm`.  The first token in an assembly
" statement is therefore treated as an instruction for all three ISAs.  This
" also covers extension opcodes without maintaining a brittle mnemonic list.
call s:VSLink('VSKeyword',     'VscAsmInstruction')
call s:VSLink('VSVariable',    'VscAsmRegister')
call s:VSLink('VSFunction',    'VscAsmLabel asmLabel asmIdentifier')
call s:VSLink('VSTypeKeyword', 'asmDirective asmType asmInclude asmMacro')
call s:VSLink('VSKeyword',     'asmCond')
call s:VSLink('VSPunctuation', 'VscAsmOperator')

function! s:VscAssemblySyntax() abort
  syntax case ignore

  " Mnemonic at the start of a statement, optionally after a colon label.
  syntax match VscAsmInstruction
        \ /^\s*\%(\%([[:alpha:]_.$][[:alnum:]_.$]*\|\d\+\):\s*\)\?\zs[[:alpha:]_][[:alnum:]_.]*\ze\%(\s\|$\)/
  syntax match VscAsmInstruction
        \ /;\s*\zs[[:alpha:]_][[:alnum:]_.]*\ze\%(\s\|$\)/

  " Named, local (.Lfoo), and numeric (1:) labels.
  syntax match VscAsmLabel
        \ /^\s*\zs\%([[:alpha:]_.$][[:alnum:]_.$]*\|\d\+\)\ze:/

  " RISC-V integer/floating/vector registers and ABI aliases, plus ARM and
  " AArch64 general, SIMD, SVE, predicate, and common system registers.
  syntax match VscAsmRegister
        \ /\<\%(x\%([0-9]\|[12][0-9]\|3[01]\)\|w\%([0-9]\|[12][0-9]\|3[01]\)\|r\%([0-9]\|1[0-5]\)\|f\%([0-9]\|[12][0-9]\|3[01]\)\|v\%([0-9]\|[12][0-9]\|3[01]\)\|z\%([0-9]\|[12][0-9]\|3[01]\)\|q\%([0-9]\|[12][0-9]\|3[01]\)\|d\%([0-9]\|[12][0-9]\|3[01]\)\|p\%([0-9]\|1[0-5]\)\)\%([.][0-9]\+[bhsdq]\)\?\>/
  syntax match VscAsmRegister
        \ /\<\%(zero\|ra\|sp\|wsp\|gp\|tp\|fp\|lr\|pc\|xzr\|wzr\|t[0-6]\|s\%([0-9]\|1[01]\)\|a[0-7]\|ft\%([0-9]\|1[01]\)\|fs\%([0-9]\|1[01]\)\|fa[0-7]\|cpsr\|spsr\|apsr\|fpscr\|fpcr\|fpsr\|nzcv\|ffr\)\>/

  syntax match VscAsmOperator /[,(){}:+*\/%<>=!&|~^-]/
  syntax match VscAsmOperator /[\[\]]/
  syntax match VscAsmOperator /#/

  " Replace generic asm.vim's [#;!|] comment rule: it mistakes ARM #1
  " immediates and ! writeback for comments.
  syntax clear asmComment
  syntax region asmComment start="/\*" end="\*/" contains=asmTodo,@Spell
  syntax match asmComment "//.*$" contains=asmTodo,@Spell
  syntax match asmComment "@.*$" contains=asmTodo,@Spell
  syntax match asmComment "^\s*#.*$" contains=asmTodo,@Spell
  syntax match asmComment "\s\zs#\s.*$" contains=asmTodo,@Spell

  syntax case match
endfunction

augroup amoled_black_shiny_assembly
  autocmd!
  autocmd BufRead,BufNewFile *.riscv,*.rv setfiletype asm
  autocmd FileType asm call <SID>VscAssemblySyntax()
augroup END

" Modern diagnostic groups used by Vim plugins and Vim 9's LSP clients.
highlight DiagnosticError guifg=#E1270E guibg=NONE gui=NONE ctermfg=160 ctermbg=NONE cterm=NONE
highlight DiagnosticWarn  guifg=#FF453A guibg=NONE gui=NONE ctermfg=203 ctermbg=NONE cterm=NONE
highlight DiagnosticInfo  guifg=#6CC7F6 guibg=NONE gui=NONE ctermfg=81  ctermbg=NONE cterm=NONE
highlight DiagnosticHint  guifg=#5BC266 guibg=NONE gui=NONE ctermfg=71  ctermbg=NONE cterm=NONE
highlight DiagnosticUnderlineError guifg=NONE guibg=NONE gui=undercurl guisp=#E1270E cterm=underline
highlight DiagnosticUnderlineWarn  guifg=NONE guibg=NONE gui=undercurl guisp=#FF453A cterm=underline
highlight DiagnosticUnderlineInfo  guifg=NONE guibg=NONE gui=undercurl guisp=#6CC7F6 cterm=underline

" ALE only sets its own defaults for groups that do not exist yet, so these
" links win, and re-sourcing this file restores them after `highlight clear`.
call s:VSLink('DiagnosticUnderlineError', 'ALEError ALEStyleError')
call s:VSLink('DiagnosticUnderlineWarn',  'ALEWarning ALEStyleWarning')
call s:VSLink('DiagnosticUnderlineInfo',  'ALEInfo')
call s:VSLink('DiagnosticError', 'ALEErrorSign ALEStyleErrorSign ALEVirtualTextError ALEVirtualTextStyleError')
call s:VSLink('DiagnosticWarn',  'ALEWarningSign ALEStyleWarningSign ALEVirtualTextWarning ALEVirtualTextStyleWarning')
call s:VSLink('DiagnosticInfo',  'ALEInfoSign ALEVirtualTextInfo')

" ---------- 16-color fallback for the Linux console ----------
" The Linux text console (a Raspberry Pi with no desktop, Ctrl-Alt-F2)
" shows only 8 colors and has no italics.  24-bit colors collapse to red and
" blue there, and italics turn into reverse video, through tmux or not.
" Inside tmux the terminal can change while Vim runs (one session attached
" from a desktop terminal and from the console), so Vim checks each second
" which terminal tmux last had input from, and switches.  Set
" g:amoled_black_shiny_16_colors to 1 or 0 to force a choice.
"
" The nearest of the console's 16 colors to each theme color, chosen so
" that colors which differ in the theme still differ here.  The console's
" foregrounds go up to 15 (bright), its backgrounds only to 7.  No italics
" (they would show as reverse video), and no cursor-line background, since
" the console has no dark gray to draw one with.
" Inside tmux Vim sees 256 colors, and tmux maps 0-15 onto the console's
" colors.  Run on the console itself ('t_Co' 8), Vim would send 8-15 as
" broken codes, but turns names of the bright colors into bold + 0-7.
let s:ansi_names = ['Black', 'DarkRed', 'DarkGreen', 'DarkYellow', 'DarkBlue',
      \ 'DarkMagenta', 'DarkCyan', 'LightGray', 'DarkGray', 'LightRed',
      \ 'LightGreen', 'Yellow', 'LightBlue', 'LightMagenta', 'LightCyan', 'White']

function! s:Ansi(color) abort
  return type(a:color) == v:t_number && &t_Co < 16 ? s:ansi_names[a:color] : a:color
endfunction

" Notes each group it sets, so the theme's settings can be put back.
function! s:Hi16(group, fg, bg, attr) abort
  let s:console_groups[a:group] = 1
  execute printf('highlight %s ctermfg=%s ctermbg=%s cterm=%s',
        \ a:group, s:Ansi(a:fg), s:Ansi(a:bg), a:attr)
endfunction

function! s:ConsolePalette() abort
  call s:Hi16('Normal', get(g:, 'amoled_black_shiny_pink_normal', 1) ? 13 : 7, 0, 'NONE')
  for [l:group, l:fg] in [
        \ ['VSComment', 6], ['VSKeyword', 11], ['VSVariable', 13], ['VSFunction', 12],
        \ ['VSStorage', 14], ['VSString', 10], ['VSType', 5], ['VSNumber', 3],
        \ ['VSSelf', 3], ['VSDecorator', 13], ['VSConstant', 9], ['VSPunctuation', 8],
        \ ['VSSource', 15], ['VSModifier', 11], ['VSTypeKeyword', 5], ['VSJavaType', 12],
        \ ['VSStringItalic', 10], ['VSMarkdownHeading', 11], ['VSMarkdownLink', 12],
        \ ['VSMarkdownItalic', 12], ['VSMarkdownQuote', 12], ['VSMarkdownCode', 5],
        \ ['VSMarkdownStrike', 7], ['VSMarkdownHtmlAttr', 11],
        \ ['LineNr', 8], ['SignColumn', 8], ['FoldColumn', 8], ['Folded', 8],
        \ ['NonText', 8], ['SpecialKey', 8], ['VertSplit', 8], ['Conceal', 8],
        \ ['TabLine', 7], ['Directory', 12], ['MoreMsg', 10], ['Question', 10],
        \ ['DiffAdd', 10], ['DiffDelete', 9], ['DiffChange', 11],
        \ ['Added', 10], ['Changed', 11], ['Removed', 9],
        \ ['DiagnosticError', 9], ['DiagnosticWarn', 11], ['DiagnosticInfo', 12],
        \ ['DiagnosticHint', 10]]
    call s:Hi16(l:group, l:fg, 'NONE', 'NONE')
  endfor
  for [l:group, l:fg] in [
        \ ['VSTodo', 11], ['VSError', 9], ['VSWarning', 9], ['VSMarkdownBold', 12],
        \ ['VSMarkdownBoldItalic', 12], ['CursorLineNr', 15], ['TabLineSel', 15]]
    call s:Hi16(l:group, l:fg, 'NONE', 'bold')
  endfor
  call s:Hi16('VSMarkdownText', 7, 0, 'NONE')
  call s:Hi16('CursorLine', 'NONE', 'NONE', 'NONE')
  call s:Hi16('CursorColumn', 'NONE', 'NONE', 'NONE')
  call s:Hi16('EndOfBuffer', 0, 'NONE', 'NONE')
  call s:Hi16('TabLineFill', 0, 0, 'NONE')
  " Selections, menus, and bars on the console's blue, cyan, and gray.
  call s:Hi16('Visual', 'NONE', 4, 'NONE')
  call s:Hi16('VisualNOS', 'NONE', 4, 'NONE')
  call s:Hi16('ColorColumn', 'NONE', 4, 'NONE')
  call s:Hi16('Search', 0, 3, 'NONE')
  call s:Hi16('IncSearch', 0, 5, 'NONE')
  call s:Hi16('MatchParen', 0, 6, 'NONE')
  call s:Hi16('Pmenu', 7, 4, 'NONE')
  call s:Hi16('PmenuSel', 0, 6, 'NONE')
  call s:Hi16('PmenuSbar', 'NONE', 4, 'NONE')
  call s:Hi16('PmenuThumb', 'NONE', 7, 'NONE')
  call s:Hi16('WildMenu', 0, 6, 'NONE')
  call s:Hi16('StatusLine', 0, 6, 'NONE')
  call s:Hi16('StatusLineNC', 0, 7, 'NONE')
  call s:Hi16('ToolbarLine', 'NONE', 4, 'NONE')
  call s:Hi16('ToolbarButton', 0, 6, 'NONE')
  call s:Hi16('DiffText', 15, 4, 'bold')
endfunction

function! s:IsConsole(term) abort
  return a:term =~# '^\%(linux\|cons\d\+\)'
endfunction

" Switch between the 24-bit theme and the console palette.
function! s:UseConsoleColors(on) abort
  if a:on == s:console_only
    return
  endif
  let s:console_only = a:on
  if a:on
    let l:theme = hlget()
    let s:console_groups = {}
    call s:ConsolePalette()
    let s:theme_hl = filter(l:theme, 'has_key(s:console_groups, v:val.name)')
  else
    for l:hl in s:theme_hl
      execute 'highlight clear' l:hl.name
    endfor
    call hlset(s:theme_hl)
  endif
  if exists('+termguicolors')
    let &termguicolors = !a:on
  endif
  if v:vim_did_enter
    redraw!
  endif
endfunction

function! s:CheckTmuxClient(timer) abort
  if exists('g:amoled_black_shiny_16_colors')
        \ || exists('s:client_job') && job_status(s:client_job) ==# 'run'
    return
  endif
  " A detached session has no client and prints nothing.
  let s:client_job = job_start(['tmux', 'display-message', '-p', '#{client_termname}'],
        \ {'out_cb': {ch, term -> empty(term) ? 0 : s:UseConsoleColors(s:IsConsole(term))},
        \  'in_io': 'null', 'err_io': 'null'})
endfunction

" The theme above was just (re)defined in 24-bit colors.
let s:console_only = 0
if exists('g:amoled_black_shiny_16_colors')
  call s:UseConsoleColors(g:amoled_black_shiny_16_colors)
elseif !empty($TMUX) && executable('tmux')
  call s:UseConsoleColors(s:IsConsole(trim(system('tmux display-message -p "#{client_termname}"'))))
else
  call s:UseConsoleColors(s:IsConsole($TERM))
endif

if exists('s:client_timer')
  call timer_stop(s:client_timer)
  unlet s:client_timer
endif
if !empty($TMUX) && executable('tmux') && has('job') && has('timers')
  let s:client_timer = timer_start(1000, function('s:CheckTmuxClient'), {'repeat': -1})
endif

" ---------- Completion and language-server mappings ----------
" Tab / Shift-Tab move through an open completion menu and otherwise insert
" their usual characters.  Enter accepts the item Tab picked, as in VS Code,
" instead of also breaking the line; with nothing picked it is a plain Enter.
inoremap <expr> <Tab>   pumvisible() ? "\<C-n>" : "\<Tab>"
inoremap <expr> <S-Tab> pumvisible() ? "\<C-p>" : "\<S-Tab>"

" auto-pairs' own Enter mapping (g:AutoPairsMapCR, off above) would run its
" {|} expansion after accepting an item too, so call it here only for a
" real Enter.
function! s:Enter() abort
  if pumvisible() && complete_info(['selected']).selected >= 0
    return "\<C-y>"
  endif
  return get(b:, 'autopairs_enabled', 0) && exists('*AutoPairsReturn')
        \ ? "\<CR>\<C-R>=AutoPairsReturn()\<CR>" : "\<CR>"
endfunction
inoremap <silent> <expr> <CR> <SID>Enter()

" clangd's #include items end with their closing quote ("ints.h\""), but
" auto-pairs already typed one, giving "ints.h"".  When an accepted item
" ends with the same quote or > that follows the cursor, drop the extra one.
function! s:DropDoubledCloser() abort
  let l:word = get(v:completed_item, 'word', '')
  let l:closer = l:word[-1:]
  let l:line = getline('.')
  " Esc ends completion with the cursor already back on the item's last
  " character; Enter, Ctrl-Y, or a typed character leave it just after.
  let l:col = col('.') - (mode() ==# 'i' ? 1 : 0)
  if l:closer !~# '["''>]' || l:line[l:col] isnot# l:closer
        \ || strpart(l:line, 0, l:col) !~# '\V' . escape(l:word, '\') . '\$'
    return
  endif
  call setline('.', strpart(l:line, 0, l:col) . strpart(l:line, l:col + 1))
endfunction

augroup vimrc_completion
  autocmd!
  autocmd CompleteDone * call s:DropDoubledCloser()
augroup END

" Whether ALE can start a language server for this buffer: the server is on
" PATH (or in the project's node_modules) and has a project root.
function! s:HasServer(buffer, executable, local_paths) abort
  return executable(a:executable)
        \ || !empty(ale#path#FindNearestExecutable(a:buffer, a:local_paths))
endfunction

function! s:HasBashLs(buffer) abort
  return s:HasServer(a:buffer,
        \ get(g:, 'ale_sh_language_server_executable', 'bash-language-server'),
        \ ['node_modules/.bin/bash-language-server'])
        \ && !empty(s:BashLsRoot(a:buffer))
endfunction

function! s:HasLspServer(buffer) abort
  let l:ft = getbufvar(a:buffer, '&filetype')
  if l:ft ==# 'python'
    return executable('pyright-langserver')
  elseif l:ft ==# 'sh'
    return s:HasBashLs(a:buffer)
  elseif l:ft ==# 'java'
    return !empty(s:jdtls)
  elseif l:ft ==# 'swift'
    return executable(get(g:, 'ale_sourcekit_lsp_executable', 'sourcekit-lsp'))
  elseif l:ft =~# '^\(java\|type\)script\(react\)\=$'
    let l:lang = matchstr(l:ft, '^\(java\|type\)script')
    return s:HasServer(a:buffer,
          \ get(g:, 'ale_' . l:lang . '_tsserver_executable', 'tsserver'),
          \ ['.yarn/sdks/typescript/bin/tsserver', 'node_modules/.bin/tsserver'])
  endif
  return 1
endfunction

" bash-language-server runs shellcheck itself, so a buffer it serves drops
" ALE's own shellcheck instead of showing every warning twice.
function! s:ShLinters() abort
  if exists(':ALEInfo') == 2 && !exists('b:ale_linters')
        \ && s:HasBashLs(bufnr('%'))
    let b:ale_linters = ['language_server']
  endif
endfunction

" jdtls keeps an Eclipse workspace per project.  Put it in the cache, not
" ALE's default (the folder above the project).
function! s:JavaWorkspace() abort
  if exists(':ALEInfo') != 2 || empty(s:jdtls)
        \ || exists('g:ale_java_eclipselsp_workspace_path')
    return
  endif
  let l:cache = empty($XDG_CACHE_HOME) ? expand('~/.cache') : $XDG_CACHE_HOME
  let b:ale_java_eclipselsp_workspace_path = l:cache . '/vim-jdtls/'
        \ . substitute(s:JavaRoot(bufnr('%')), '[\\/:]', '%', 'g')
endfunction

" Buffer-local, so gd, gr, and K keep Vim's meaning everywhere else.
function! s:AleLspMaps() abort
  if exists(':ALEHover') != 2 || !s:HasLspServer(bufnr('%'))
    return
  endif
  nnoremap <buffer> <silent> gd :ALEGoToDefinition<CR>
  nnoremap <buffer> <silent> gr :ALEFindReferences<CR>
  nnoremap <buffer> <silent> K  :ALEHover<CR>
  " Completion menu is shown but nothing is inserted or selected until
  " Tab / Ctrl-N, so typing and Enter are never hijacked.
  setlocal completeopt=menuone,noinsert,noselect
  if has('popupwin')
    setlocal completeopt+=popup
  endif
endfunction

function! s:AleDiagnosticMaps() abort
  if exists(':ALENextWrap') != 2
    return
  endif
  nnoremap <buffer> <silent> ]e :ALENextWrap<CR>
  nnoremap <buffer> <silent> [e :ALEPreviousWrap<CR>
endfunction

" Once per session, say why a C/C++ buffer has no diagnostics.
function! s:CHint() abort
  if exists('s:c_hint_shown')
    return
  endif
  let l:missing = []
  if exists(':ALEInfo') != 2
    call add(l:missing, 'ALE plugin')
  endif
  if !executable(get(g:, 'ale_c_clangd_executable', 'clangd'))
    call add(l:missing, 'clangd')
  endif
  if empty(l:missing)
    return
  endif
  let s:c_hint_shown = 1
  echohl WarningMsg
  echomsg 'vimrc: no C/C++ diagnostics (missing ' . join(l:missing, ', ')
        \ . '). Run: ' . fnameescape(s:repo_dir . '/scripts/doctor.sh')
  echohl None
endfunction

augroup vimrc_ale
  autocmd!
  autocmd FileType sh call s:ShLinters()
  autocmd FileType java call s:JavaWorkspace()
  autocmd FileType c,cpp,python,sh,java,swift,javascript,javascriptreact,typescript,typescriptreact
        \ call s:AleLspMaps()
  autocmd FileType c,cpp,sh,python,java,swift,javascript,javascriptreact,typescript,typescriptreact
        \ call s:AleDiagnosticMaps()
  autocmd FileType c,cpp call s:CHint()
  " ALE has no per-buffer lint-on-change switch; javac is slow, so wait for
  " a longer pause before checking Java.
  autocmd FileType java let b:ale_lint_delay = 1500
augroup END
