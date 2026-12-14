import { createApp } from "vue";
import App from "./App.vue";
import { router } from "./router";
import { startDensity, startTheme } from "@/app/theme";
import { tip } from "./ui/tooltip";
import "@fontsource/onest/400.css";
import "@fontsource/onest/500.css";
import "@fontsource/onest/600.css";
import "@/ui/styles/tokens.css";
import "@/ui/styles/base.css";
import "@/ui/styles/popover.css";
import "@/ui/styles/calendar.css";

startTheme();
startDensity();

const app = createApp(App)
  .use(router)
  .directive("tip", tip)
  // Phosphor icon defaults
  .provide("weight", "regular")
  .provide("size", 16);

// Shown once the first route is settled: the session is known and any
// redirect done (to /welcome without a workspace), so no other screen
// flashes on the way. A failed one still shows the app, with its error.
const mount = () => app.mount("#app");
router.isReady().then(mount, mount);
