import { defineStore } from "pinia";
import { ref } from "vue";
import { asList, fetchNui, onNuiMessage } from "@/utils/nui";
import { useAppStore } from "@/stores/app";

export interface NpcOption {
    id: string;
    label: string;
}

const MOCK_ANSWERS: Record<string, { text: string; close?: boolean }> = {
    buy: { text: "Here: HS-7K2Q9. Works only for you, only once. Don't lose it." },
    code: { text: "Your code is HS-7K2Q9. Use it already." },
    about: { text: "HSChat. Where people who don't want to be found do business. No code, no entry." },
    leave: { text: "Then stop wasting my time.", close: true },
};

type NpcChannel = "npc" | "shop";

const ENDPOINTS: Record<NpcChannel, string> = { npc: "npc:option", shop: "shop:npc-option" };

interface NpcAnswer {
    text: string;
    close?: boolean;
    options?: NpcOption[];
    offer?: { total: number };
}

export const useNpcStore = defineStore("npc", () => {
    const name = ref("Rex");
    const text = ref("You look lost. What do you want?");
    const options = ref<NpcOption[]>([
        { id: "buy", label: "Get a code ($500)" },
        { id: "code", label: "What was my code?" },
        { id: "about", label: "What is this?" },
        { id: "leave", label: "Leave" },
    ]);
    const error = ref<string | null>(null);
    const busy = ref(false);
    const done = ref(false);
    const channel = ref<NpcChannel>("npc");
    const offer = ref<{ total: number } | null>(null);
    const labels = ref({ send: "Offer", back: "Back" });

    onNuiMessage("npc:open", (payload) => {
        name.value = payload?.name ?? "";
        text.value = payload?.text ?? "";
        options.value = asList<NpcOption>(payload?.options);
        channel.value = payload?.channel === "shop" ? "shop" : "npc";
        if (payload?.labels) labels.value = { ...labels.value, ...payload.labels };
        offer.value = null;
        error.value = null;
        busy.value = false;
        done.value = false;
        useAppStore().open("npc");
    });

    onNuiMessage("npc:say", (payload) => {
        if (payload?.text) text.value = payload.text;
    });

    onNuiMessage("npc:close", () => {
        const app = useAppStore();
        if (app.view === "npc") app.view = "none";
    });

    async function choose(id: string, value?: number) {
        busy.value = true;
        error.value = null;
        const response = await fetchNui<NpcAnswer>(ENDPOINTS[channel.value], { id, value }, MOCK_ANSWERS[id]);
        busy.value = false;

        if (!response.success || !response.data) {
            error.value = response.error ?? "";
            return;
        }

        const answer = response.data;
        if (answer.text) text.value = answer.text;
        if (answer.options) options.value = asList<NpcOption>(answer.options);
        offer.value = answer.offer ?? null;
        if (answer.close) done.value = true;
    }

    function cancelOffer() {
        offer.value = null;
    }

    function leave() {
        if (busy.value || done.value) return;
        offer.value = null;
        choose("leave");
    }

    return { name, text, options, error, busy, done, channel, offer, labels, choose, cancelOffer, leave };
});
