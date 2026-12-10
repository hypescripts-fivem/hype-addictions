import { defineStore } from "pinia";
import { ref } from "vue";
import { fetchNui, isNative, onNuiMessage } from "@/utils/nui";
import { startRingback, startRingtone, stopRingback } from "@/utils/ringback";
import { usePhoneStore } from "@/stores/phone";

export interface PhoneCall {
    id?: number;
    kind: "dealer" | "player" | "unknown";
    role: "out" | "in";
    dealer?: string;
    number: string;
    state: "ringing" | "active" | "ended";
    text: string;
    startedAt?: number;
    muted?: boolean;
    speaker?: boolean;
    held?: boolean;
    heldByMe?: boolean;
}

export const useCallsStore = defineStore("calls", () => {
    const phone = usePhoneStore();
    const current = ref<PhoneCall | null>(null);
    let timer: ReturnType<typeof setTimeout> | null = null;

    function clearTimer() {
        if (timer) clearTimeout(timer);
        timer = null;
    }

    function end(text: string, delay = 1300) {
        const call = current.value;
        if (!call) return;
        stopRingback();
        clearTimer();
        call.state = "ended";
        call.text = text;
        timer = setTimeout(() => {
            timer = null;
            if (current.value === call) current.value = null;
            if (phone.open) phone.loadRecents();
        }, delay);
    }

    async function dial(target: { dealer?: string; number?: string }) {
        clearTimer();
        const contact = target.dealer ? phone.contacts.find((entry) => entry.id === target.dealer) : undefined;
        current.value = {
            kind: target.dealer ? "dealer" : "unknown",
            role: "out",
            dealer: target.dealer,
            number: contact?.number ?? target.number ?? "",
            state: "ringing",
            text: "Ringing…",
        };
        const call = current.value;

        if (!phone.sim || phone.signal === 0) return end(!phone.sim ? "No SIM card" : "No service", 1500);
        startRingback();

        const result = await phone.call(target);
        if (current.value !== call || call.state !== "ringing") return;
        if (result.error) return end(result.error, 1500);
        if (result.busy) return end("Busy", 1800);

        if (result.unknown) {
            timer = setTimeout(() => end("The number you dialed is not available", 2200), 1500);
            return;
        }

        if (result.call) {
            call.kind = "player";
            call.id = result.call;
            if (result.number) call.number = result.number;
            return;
        }

        call.kind = "dealer";
        if (result.dealer) call.dealer = result.dealer;
        timer = setTimeout(() => end("No answer"), (result.seconds ?? 5) * 1000);
    }

    async function answer() {
        const call = current.value;
        if (!call?.id || call.role !== "in" || call.state !== "ringing") return;
        const response = await fetchNui("phone:call-answer", { id: call.id }, {});
        if (!response.success) {
            call.text = response.error ?? "Could not answer.";
            return;
        }
        if (!isNative) activate(call.id, 0);
    }

    async function decline() {
        const call = current.value;
        if (!call?.id) return;
        await fetchNui("phone:call-decline", { id: call.id }, {});
        end("Declined", 600);
    }

    async function hangUp() {
        const call = current.value;
        if (!call || call.state === "ended") return;
        if (call.id) await fetchNui("phone:call-hangup", { id: call.id }, {});
        end("Call ended", 600);
    }

    async function toggleMute() {
        const call = current.value;
        if (!call?.id || call.state !== "active") return;
        const next = !call.muted;
        const response = await fetchNui<{ muted: boolean }>("phone:call-mute", { id: call.id, muted: next }, { muted: next });
        if (response.success) call.muted = response.data?.muted ?? next;
    }

    async function toggleHold() {
        const call = current.value;
        if (!call?.id || call.state !== "active") return;
        if (call.held && !call.heldByMe) return;
        const next = !call.held;
        const response = await fetchNui<{ held: boolean }>("phone:call-hold", { id: call.id, held: next }, { held: next });
        if (!response.success) return;
        call.held = response.data?.held ?? next;
        call.heldByMe = call.held;
    }

    onNuiMessage("phone:call-hold", (payload) => {
        const call = current.value;
        if (!call || call.id !== Number(payload?.id)) return;
        call.held = payload.held === true;
        call.heldByMe = call.held && payload.mine === true;
    });

    async function toggleSpeaker() {
        const call = current.value;
        if (!call || call.state !== "active") return;
        const next = !call.speaker;
        const response = await fetchNui<{ on: boolean }>("phone:call-speaker", { id: call.id, on: next }, { on: next });
        if (response.success) call.speaker = response.data?.on ?? next;
    }

    function activate(id: number, elapsed: number) {
        const call = current.value;
        if (!call || call.id !== id) return;
        stopRingback();
        clearTimer();
        call.state = "active";
        call.text = "";
        call.startedAt = Date.now() - elapsed * 1000;
    }

    onNuiMessage("phone:call-incoming", (payload) => {
        if (typeof payload?.id !== "number") return;
        clearTimer();
        current.value = { id: payload.id, kind: "player", role: "in", number: String(payload.number ?? ""), state: "ringing", text: "Incoming call" };
        startRingtone();
    });

    onNuiMessage("phone:call-active", (payload) => activate(Number(payload?.id), 0));

    onNuiMessage("phone:call-ended", (payload) => {
        const call = current.value;
        if (!call || call.id !== Number(payload?.id) || call.state === "ended") return;
        const reason = payload?.reason;
        if (reason === "ended") end("Call ended");
        else if (call.role === "out") end(reason === "declined" ? "Busy" : "No answer", 1800);
        else end("Missed call");
    });

    onNuiMessage("phone:call-sync", (payload) => {
        if (!payload) {
            if (current.value?.kind === "player" && current.value.state !== "ended") {
                stopRingback();
                current.value = null;
            }
            return;
        }

        const id = Number(payload.id);
        if (current.value?.id !== id) {
            current.value = { id, kind: "player", role: payload.role === "out" ? "out" : "in", number: String(payload.number ?? ""), state: "ringing", text: payload.role === "out" ? "Ringing…" : "Incoming call" };
            if (payload.state !== "active") (payload.role === "out" ? startRingback : startRingtone)();
        }
        if (payload.state === "active") {
            activate(id, Number(payload.elapsed) || 0);
            if (current.value) {
                current.value.held = payload.held === true;
                current.value.heldByMe = payload.heldByMe === true;
            }
        }
    });

    return { current, dial, answer, decline, hangUp, toggleMute, toggleHold, toggleSpeaker };
});
