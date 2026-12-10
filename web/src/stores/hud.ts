import { defineStore } from "pinia";
import { ref } from "vue";
import { asList, isNative, onNuiMessage } from "@/utils/nui";

export interface HudBar {
    id: string;
    label: string;
    level: number;
}

const mock: HudBar[] = [
    { id: "weed", label: "CANNABIS", level: 18 },
    { id: "alcohol", label: "ALCOHOL", level: 63 },
];

export const useHudStore = defineStore("hud", () => {
    const bars = ref<HudBar[]>(isNative ? [] : mock);

    function set(next: HudBar[]) {
        bars.value = next;
    }

    onNuiMessage("hud:set", (payload) => set(asList<HudBar>(payload?.bars)));

    return { bars, set };
});
