/** @type {import('tailwindcss').Config} */
module.exports = {
  content: ["./index.html"],
  theme: {
    extend: {
      fontFamily: {
        sans: ['Inter', 'Inter Fallback', 'system-ui', '-apple-system', 'sans-serif'],
        mono: ['JetBrains Mono', 'JetBrains Mono Fallback', 'ui-monospace', 'SFMono-Regular', 'monospace'],
      },
      colors: {
        parchment: '#F7FAF8',
        ivory: '#FFFFFF',
        sand: '#DCE5E0',
        sandsoft: '#F1F5F3',
        forest: {
          DEFAULT: '#1D3C2E',
          mid: '#254C3A',
          dark: '#142B21',
          soft: '#E7F0EB',
        },
        terra: {
          DEFAULT: '#1D3C2E',
          dark: '#142B21',
          soft: '#E7F0EB',
        },
        charcoal: '#14261E',
        olive: '#5B7266',
      },
    },
  },
  plugins: [],
};
