import { configDefaults, defineConfig } from "vitest/config";
import react from "@vitejs/plugin-react";
import path from "path";

export default defineConfig({
  plugins: [react()],
  resolve: {
    alias: {
      "@": path.resolve(__dirname, "./src"),
    },
  },
  test: {
    environment: "jsdom",
    globals: true,
    // e2e/ holds Playwright specs (run with `pnpm exec playwright test`);
    // Vitest can't execute them and fails the whole run if it picks them up.
    exclude: [...configDefaults.exclude, "e2e/**"],
  },
});
