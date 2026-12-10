import { createApp } from "vue";
import { createPinia } from "pinia";
import "@fontsource-variable/plus-jakarta-sans";
import "@vezironi/veyra-ui/style.css";
import "./style.css";
import App from "./App.vue";
import { fetchNui, onNuiMessage, setDebug } from "./utils/nui";
import { setLocales } from "./stores/i18n";

const app = createApp(App);

app.use(createPinia());
app.mount("#app");

onNuiMessage("setConfig", (payload) => {
    setDebug(payload?.debug);
    setLocales(payload?.locales);
});

onNuiMessage("nuiReady", () => fetchNui("nui-ready"));
