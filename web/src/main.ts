import { createApp } from "vue";
import App from "./App.vue";
import { router } from "./router";
import "@fontsource/onest/400.css";
import "@fontsource/onest/500.css";
import "@fontsource/onest/600.css";
import "./styles/tokens.css";
import "./styles/base.css";

createApp(App).use(router).mount("#app");
