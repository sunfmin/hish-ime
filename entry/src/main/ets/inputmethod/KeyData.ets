export interface QuickButton {
  label: string;
  payload: string;
  sendEnter?: boolean;
}

export interface QuickGroup {
  id: string;
  label: string;
  buttons: QuickButton[];
}

// Every group has exactly 7 buttons so every cell in the 7-column grid has identical size.
export const QUICK_GROUPS: QuickGroup[] = [
  // tmux, with the backtick prefix2 the Pad's ~/.tmux.conf sets. Scrollback
  // needs no key: swiping on the keyboard scrolls (wheel events, copy mode).
  {
    id: 'win',
    label: '窗口',
    buttons: [
      { label: '+窗口', payload: '`c' },
      { label: '上一个', payload: '`p' },
      { label: '下一个', payload: '`n' },
      { label: '上一次', payload: '`l' },
      { label: '列表', payload: '`w' },
      { label: '改名', payload: '`,' },
      { label: '关窗口', payload: '`&' }
    ]
  },
  {
    id: 'pane',
    label: '窗格',
    buttons: [
      { label: '左右分', payload: '`%' },
      { label: '上下分', payload: '`"' },
      { label: '换窗格', payload: '`o' },
      { label: '放大', payload: '`z' },
      { label: '换布局', payload: '` ' },
      { label: '粘贴', payload: '`]' },
      { label: '关闭', payload: '`x' }
    ]
  },
  {
    id: 'cmd',
    label: '命令',
    buttons: [
      { label: 'ls -la', payload: 'ls -la', sendEnter: true },
      { label: 'cd ..', payload: 'cd ..', sendEnter: true },
      { label: 'cd ~', payload: 'cd ~', sendEnter: true },
      { label: 'git st', payload: 'git status', sendEnter: true },
      { label: 'git diff', payload: 'git diff', sendEnter: true },
      { label: 'clear', payload: 'clear', sendEnter: true },
      { label: 'exit', payload: 'exit', sendEnter: true }
    ]
  },
  {
    id: 'agy',
    label: 'agy',
    buttons: [
      { label: '/model', payload: '/model', sendEnter: true },
      { label: '/compact', payload: '/compact', sendEnter: true },
      { label: '/diff', payload: '/diff', sendEnter: true },
      { label: '/clear', payload: '/clear', sendEnter: true },
      { label: '/resume', payload: '/resume', sendEnter: true },
      { label: '/usage', payload: '/usage', sendEnter: true },
      { label: 'agy', payload: 'agy', sendEnter: true }
    ]
  },
  {
    id: 'ctrl',
    label: 'Ctrl',
    buttons: [
      { label: '^C', payload: '\x03' },
      { label: '^D', payload: '\x04' },
      { label: '^L', payload: '\x0c' },
      { label: '^R', payload: '\x12' },
      { label: '^Z', payload: '\x1a' },
      { label: '^O', payload: '\x0f' },
      { label: '^J', payload: '\x0a' }
    ]
  },
  {
    id: 'sym',
    label: '符号',
    buttons: [
      { label: '`', payload: '`' },
      { label: '<', payload: '<' },
      { label: '>', payload: '>' },
      { label: '$', payload: '$' },
      { label: '&', payload: '&' },
      { label: '*', payload: '*' },
      { label: '\\', payload: '\\' }
    ]
  }
];
