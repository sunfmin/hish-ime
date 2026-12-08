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
  {
    id: 'tmux',
    label: 'tmux',
    buttons: [
      { label: '+窗口', payload: '`c' },
      { label: '左右分', payload: '`%' },
      { label: '上下分', payload: '`"' },
      { label: '换窗格', payload: '`o' },
      { label: '放大', payload: '`z' },
      { label: '翻历史', payload: '`[' },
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
