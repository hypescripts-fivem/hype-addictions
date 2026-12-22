import { defineStore } from "pinia";
import { ref } from "vue";
import { asList, isNative, onNuiMessage } from "@/utils/nui";

export interface HudBar {
    id: string;
    label: string;
    level: number;
    // In withdrawal
    low?: boolean;
}

const mock: HudBar[] = [
    { id: "weed", label: "Cannabis", level: 18, low: true },
    { id: "alcohol", label: "Alcohol", level: 63 },
];

export const useHudStore = defineStore("hud", () => {
    const bars = ref<HudBar[]>(isNative ? [] : mock);

    function set(next: HudBar[]) {
        bars.value = next;
    }

    onNuiMessage("hud:set", (payload) => set(asList<HudBar>(payload?.bars)));

    return { bars, set };
});
