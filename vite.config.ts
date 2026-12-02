import { defineConfig } from 'vitest/config';
import react from '@vitejs/plugin-react';

export default defineConfig({
  base: './',
  plugins: [react()],
  test: {
    environment: 'node',
    include: ['src/**/*.test.ts', 'src/**/*.test.tsx'],
    // ROM tests emulate thousands of frames; slow CI runners need more than the 5s default
    testTimeout: 30_000,
  },
});
