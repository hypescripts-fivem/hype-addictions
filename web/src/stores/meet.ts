import { defineStore } from "pinia";
import { ref } from "vue";
import { fetchNui, isNative, onNuiMessage } from "@/utils/nui";
import { useAppStore } from "@/stores/app";

export interface MeetLabels {
    pay: string;
    offer: string;
    leave: string;
    back: string;
    send: string;
    goods: string;
    safe: string;
    talk: string;
}

export type MeetTopic = "offer" | "goods" | "safe" | "talk";

const MOCK_ANSWERS: Record<MeetTopic, string> = {
    offer: "Go on. What's your number?",
    goods: "Fresh batch. Smell that.",
    safe: "Quiet night. Nobody's around.",
    talk: "Don't ask too many questions.",
};

export const useMeetStore = defineStore("meet", () => {
    const name = ref("Tony");
    const text = ref("10 joints, $1200. Got the money?");
    const total = ref(1200);
    const currency = ref("$");
    const error = ref<string | null>(null);
    const busy = ref(false);
    const thinking = ref(false);
    const done = ref(false);
    const asked = ref<Partial<Record<MeetTopic, boolean>>>({});
    const labels = ref<MeetLabels>({
        pay: "Pay", offer: "Make an offer…", leave: "Walk away", back: "Back", send: "Offer",
        goods: "Let me see it first", safe: "Cops around?", talk: "How's business?",
    });

    onNuiMessage("meet:open", (payload) => {
        name.value = payload?.name ?? "";
        text.value = payload?.text ?? "";
        total.value = Number(payload?.total) || 0;
        currency.value = payload?.currency ?? "$";
        if (payload?.labels) labels.value = payload.labels;
        error.value = null;
        busy.value = false;
        thinking.value = false;
        done.value = false;
        asked.value = {};
        useAppStore().open("meet");
    });

    onNuiMessage("meet:close", () => {
        const app = useAppStore();
        if (app.view === "meet") app.view = "none";
    });

    async function pay() {
        busy.value = true;
        error.value = null;
        const response = await fetchNui<{ text?: string }>("meet:pay", {}, isNative ? undefined : { text: "Pleasure." });
        busy.value = false;

        if (!response.success) {
            error.value = response.error ?? "";
            return;
        }
        if (response.data?.text) text.value = response.data.text;
        done.value = true;
    }

    async function ask(topic: MeetTopic) {
        busy.value = true;
        error.value = null;
        const response = await fetchNui<{ text: string }>("meet:ask", { topic }, { text: MOCK_ANSWERS[topic] });
        busy.value = false;

        if (!response.success || !response.data) {
            error.value = response.error ?? "";
            return false;
        }

        text.value = response.data.text;
        if (topic !== "offer") asked.value[topic] = true;
        return true;
    }

    async function offer(amount: number) {
        busy.value = true;
        thinking.value = true;
        error.value = null;
        const response = await fetchNui<{ result: string; text: string; total?: number }>(
            "meet:offer", { total: amount }, { result: "counter", text: "Nah. $1100, final.", total: 1100 });
        busy.value = false;
        thinking.value = false;

        if (!response.success || !response.data) {
            error.value = response.error ?? "";
            return false;
        }

        text.value = response.data.text;
        if (response.data.total) total.value = response.data.total;
        if (response.data.result !== "counter") done.value = true;
        return true;
    }

    async function leave() {
        busy.value = true;
        error.value = null;
        const response = await fetchNui<{ text?: string }>("meet:leave", {}, { text: "Your loss." });
        busy.value = false;
        if (response.data?.text) text.value = response.data.text;
        done.value = true;
    }

    return { name, text, total, currency, error, busy, thinking, done, asked, labels, pay, ask, offer, leave };
});
