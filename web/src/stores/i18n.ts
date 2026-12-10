import { reactive } from "vue";
import english from "../../../locales/en.json";

const texts = reactive<Record<string, string>>({});

export function setLocales(list: unknown) {
    if (!list || typeof list !== "object") return;
    for (const [key, value] of Object.entries(list as Record<string, unknown>)) {
        if (typeof value === "string") texts[key] = value;
    }
}

export function t(key: string): string {
    return texts[key] ?? (english as Record<string, string>)[key] ?? key;
}
