import type { Config } from 'tailwindcss'

export default <Partial<Config>>{
  theme: {
    extend: {
      boxShadow: {
        '2xs': '0 1px 2px 0 rgb(15 23 42 / 0.04)',
        xs: '0 1px 3px 0 rgb(15 23 42 / 0.07), 0 1px 2px -1px rgb(15 23 42 / 0.05)'
      },
      opacity: {
        12: '0.12'
      }
    }
  }
}
