import { createApp } from "vue";
import App from "./App.vue";
import { router } from "./router";
import { startTheme } from "./theme";
import { tip } from "./ui/tooltip";
import "@fontsource/onest/400.css";
import "@fontsource/onest/500.css";
import "@fontsource/onest/600.css";
import "./styles/tokens.css";
import "./styles/base.css";

startTheme();

createApp(App)
  .use(router)
  .directive("tip", tip)
  // Phosphor icon defaults
  .provide("weight", "regular")
  .provide("size", 16)
  .mount("#app");
