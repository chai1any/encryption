import { defineConfig } from "cf/config";

export default defineConfig({
	worker: {
		name: "encryption-red",
		compatibilityDate: "2026-12-01",
		assets: {
			notFoundHandling: "404-page",
		},
		domains: [
			"encryption.red",
		],
	},
});
