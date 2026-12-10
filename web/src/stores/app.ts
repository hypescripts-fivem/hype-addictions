import { defineStore } from "pinia";
import { ref } from "vue";
import { fetchNui, isNative } from "@/utils/nui";

export type View = "none" | "shop" | "admin" | "meet" | "test" | "npc" | "hackos";

export const useAppStore = defineStore("app", () => {
    const preview = new URLSearchParams(window.location.search).get("view");
    const view = ref<View>(!isNative && (preview === "shop" || preview === "admin" || preview === "meet" || preview === "npc" || preview === "hackos") ? preview
        : !isNative && (preview === "test-blow" || preview === "test-swab") ? "test" : "none");

    function open(next: View) {
        view.value = next;
    }

    function close() {
        if (view.value === "none") return;
        view.value = "none";
        fetchNui("close");
    }

    return { view, open, close };
});
