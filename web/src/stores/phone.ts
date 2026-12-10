import { defineStore } from "pinia";
import { ref } from "vue";
import { asList, fetchNui, isNative, onNuiMessage } from "@/utils/nui";
import { defaultWallpaper, toWallpaperId } from "@/components/phone/wallpapers";

export interface Contact {
    id: string;
    kind: "dealer" | "player";
    name: string;
    number: string;
    saved: boolean;
    unread: number;
    blocked: boolean;
    last: string;
    lastAt?: number;
    area?: string;
    rating?: { score: number; votes: number };
    canRate?: boolean;
}

export const isSms = (id?: string | null) => typeof id === "string" && id.startsWith("sms:");

export const onlyDigits = (value?: string | null) => (value ?? "").replace(/\D/g, "");

export function formatNumber(value?: string | null) {
    const digits = onlyDigits(value);
    return digits.length === 7 ? `${digits.slice(0, 3)}-${digits.slice(3)}` : digits;
}

export function typedNumber(value: string) {
    const digits = onlyDigits(value).slice(0, 7);
    return digits.length > 3 ? `${digits.slice(0, 3)}-${digits.slice(3)}` : digits;
}

export const isNumberName = (name?: string | null) => /^[\d\s()+-]*$/.test(name ?? "");

const palette = ["#e8710a", "#1a73e8", "#d93025", "#188038", "#9334e6", "#c5221f", "#007b83"];
export function contactColour(id: string) {
    let hash = 0;
    for (const char of id) hash = (hash * 31 + char.charCodeAt(0)) >>> 0;
    return palette[hash % palette.length];
}

const nowSeconds = () => Math.floor(Date.now() / 1000);

function toContact(raw: any): Contact | null {
    if (!raw || typeof raw.id !== "string" || raw.id === "") return null;
    const id: string = raw.id;
    const number = typeof raw.number === "string" && raw.number !== "" ? raw.number : isSms(id) ? formatNumber(id.slice(4)) : "";
    return {
        ...raw,
        id,
        kind: raw.kind === "dealer" || raw.kind === "player" ? raw.kind : isSms(id) ? "player" : "dealer",
        name: typeof raw.name === "string" && raw.name !== "" ? raw.name : number || id,
        number,
        saved: raw.saved === true,
        unread: Number(raw.unread) || 0,
        blocked: raw.blocked === true,
        last: typeof raw.last === "string" ? raw.last : "",
        lastAt: Number(raw.lastAt) || 0,
    };
}

const toContacts = (value: unknown) => asList<unknown>(value).map(toContact).filter((entry): entry is Contact => entry !== null);

export interface PhoneProfile {
    name: string | null;
    color: string | null;
}

export type SimLevel = "fresh" | "used" | "burned";

function toSimLevel(value: unknown): SimLevel | null {
    return value === "fresh" || value === "used" || value === "burned" ? value : null;
}

export const profileColors = ["#e8710a", "#1a73e8", "#d93025", "#188038", "#9334e6", "#007b83", "#5f6368"];

export interface GpsDeal {
    name: string;
    point?: { x: number; y: number };
    distance: number;
    bearing: number;
    seconds?: number | null;
    met: boolean;
}

export interface RecentCall {
    id: number;
    number: string;
    dealer?: string;
    name?: string;
    outcome: "no_answer" | "unknown" | "busy" | "out_answered" | "in_answered" | "missed" | "declined";
    duration?: number;
    at: number;
}

export interface WalletAccount {
    id: string;
    amount: number;
}

export type MessageStatus = "pending" | "sent" | "delivered" | "read";

export interface PhoneMessage {
    from: "me" | "them";
    text: string;
    status?: MessageStatus;
}

export interface Reply {
    id: string;
    text: string;
    slot?: "amount" | "price";
    item?: string;
}

const mockDealers: Contact[] = [
    { id: "tony", kind: "dealer", name: "Tony", number: "555-0143", saved: false, unread: 0, last: "", blocked: false, area: "South Side", rating: { score: 2.7, votes: 14 } },
    { id: "rosa", kind: "dealer", name: "Rosa", number: "555-0177", saved: false, unread: 0, last: "", blocked: false, area: "Vinewood", rating: { score: 3.6, votes: 9 } },
    { id: "vincent", kind: "dealer", name: "Vincent", number: "555-0199", saved: false, unread: 0, last: "", blocked: false, area: "Richman", rating: { score: 4.4, votes: 22 } },
    { id: "doc", kind: "dealer", name: "Doc", number: "555-0110", saved: false, unread: 0, last: "", blocked: true, area: "Docks", rating: { score: 4, votes: 0 } },
];

const mockNow = nowSeconds();
const mockContacts: Contact[] = [
    { ...mockDealers[0], saved: true, unread: 1, last: "$1200 for 10. Deal?", lastAt: mockNow - 300, canRate: true },
    { id: "sms:5550188", kind: "player", name: "Mike", number: "555-0188", saved: true, unread: 0, last: "see you there", lastAt: mockNow - 3600, blocked: false },
    { id: "sms:5552231", kind: "player", name: "555-2231", number: "555-2231", saved: false, unread: 2, last: "you still selling?", lastAt: mockNow - 60, blocked: false },
    { id: "sms:5556610", kind: "player", name: "Jess", number: "555-6610", saved: true, unread: 0, last: "", lastAt: 0, blocked: false },
];

const mockReplies: Reply[] = [
    { id: "ask_menu", text: "What do you have?" },
    { id: "order", text: "I want ___ Joint", slot: "amount", item: "hype_joint" },
    { id: "offer", text: "My offer is $___", slot: "price" },
    { id: "accept", text: "Deal" },
    { id: "cancel", text: "Forget it" },
];

export interface UnlockResult {
    unlocked: boolean;
    attemptsLeft?: number;
    lockSeconds?: number;
    error?: string;
}

const MOCK_PIN = "1234";

export const usePhoneStore = defineStore("phone", () => {
    const query = new URLSearchParams(window.location.search);
    const preview = !isNative && query.get("view") === "phone";
    const previewSetup = preview && query.get("setup") === "1";
    const previewLocked = preview && !previewSetup && query.get("locked") === "1";
    const previewReady = preview && !previewSetup && !previewLocked;

    const setupDone = ref(!previewSetup);
    const locked = ref(previewLocked);
    const hasPin = ref(previewLocked);
    const wallpaper = ref(defaultWallpaper);
    const lockSeconds = ref(0);
    let lockUntil = 0;
    let lockTimer: ReturnType<typeof setInterval> | null = null;

    function setLockout(seconds: number) {
        if (lockTimer) clearInterval(lockTimer);
        lockTimer = null;
        lockSeconds.value = Math.max(0, Math.ceil(seconds));
        if (lockSeconds.value <= 0) return;
        lockUntil = Date.now() + lockSeconds.value * 1000;
        lockTimer = setInterval(() => {
            lockSeconds.value = Math.max(0, Math.ceil((lockUntil - Date.now()) / 1000));
            if (lockSeconds.value <= 0 && lockTimer) {
                clearInterval(lockTimer);
                lockTimer = null;
            }
        }, 250);
    }

    const open = ref(preview);
    const brand = ref("HYPE");
    const signal = ref(4);
    const vpn = ref(false);
    const vpnPlan = ref({ seconds: preview ? 13 * 3600 + 1200 : 0, price: 250, hours: 24 });

    function applyVpn(state: any) {
        if (!state || typeof state !== "object") return;
        vpn.value = state.on === true;
        vpnPlan.value = {
            seconds: Number(state.seconds) || 0,
            price: Number(state.price ?? vpnPlan.value.price),
            hours: Number(state.hours ?? vpnPlan.value.hours),
        };
    }
    const battery = ref(preview ? 76 : 100);
    const sim = ref<string | null>(preview ? "555-0142" : null);
    const simLevel = ref<SimLevel | null>(preview ? "used" : null);
    const serial = ref<string | null>(preview ? "HX7KQ2M9AD" : null);
    const profile = ref<PhoneProfile>(preview && !previewSetup ? { name: "Ghost", color: "#9334e6" } : { name: null, color: null });
    const gps = ref<GpsDeal | null>(preview ? { name: "Tony", point: { x: 87.4, y: -1959.2 }, distance: 640, bearing: 35, seconds: 412, met: false } : null);
    const routeLine = ref<{ x: number; y: number }[]>(preview ? [
        { x: 300, y: -1500 }, { x: 300, y: -1620 }, { x: 240, y: -1700 }, { x: 190, y: -1760 },
        { x: 190, y: -1860 }, { x: 140, y: -1910 }, { x: 87.4, y: -1959.2 },
    ] : []);
    const pin = ref<{ x: number; y: number; label: string } | null>(null);
    const position = ref<{ x: number; y: number } | null>(preview ? { x: 300, y: -1500 } : null);
    const wallet = ref<WalletAccount[]>([]);
    const contacts = ref<Contact[]>(previewReady ? mockContacts.map((entry) => ({ ...entry })) : []);
    const threads = ref<Record<string, PhoneMessage[]>>(preview ? {
        tony: [
            { from: "them", text: "What do you need?" },
            { from: "me", text: "10 joint" },
            { from: "them", text: "$1200 for 10. Deal?" },
        ],
        "sms:5550188": [
            { from: "me", text: "you around tonight?", status: "read" },
            { from: "them", text: "yeah, by the pier at 10" },
            { from: "me", text: "ok", status: "read" },
            { from: "them", text: "see you there" },
        ],
        "sms:5552231": [
            { from: "them", text: "hey, got your number from Mike" },
            { from: "them", text: "you still selling?" },
        ],
    } : {});
    const replies = ref<Record<string, Reply[]>>({});
    const incoming = ref<{ dealer: string; name: string; text: string; at: number } | null>(null);
    const typingDealers = ref<Record<string, boolean>>(previewReady ? { tony: true } : {});
    const typingTimers: Record<string, ReturnType<typeof setTimeout>> = {};

    function markThreadRead(dealer: string) {
        for (const message of threads.value[dealer] ?? []) {
            if (message.from === "me" && message.status !== "pending") message.status = "read";
        }
    }

    function setDealerTyping(dealer: string, on: boolean) {
        clearTimeout(typingTimers[dealer]);
        if (on) {
            typingDealers.value[dealer] = true;
            typingTimers[dealer] = setTimeout(() => { delete typingDealers.value[dealer]; }, 15000);
        } else {
            delete typingDealers.value[dealer];
        }
    }

    onNuiMessage("phone:dealer-status", (payload) => {
        const dealer = typeof payload?.dealer === "string" ? payload.dealer : null;
        if (!dealer) return;
        markThreadRead(dealer);
        if (payload.status === "typing" && !isSms(dealer)) setDealerTyping(dealer, true);
    });

    function markRead(dealer: string) {
        const contact = contacts.value.find((entry) => entry.id === dealer);
        if (!contact || !contact.unread) return;
        contact.unread = 0;
        // Tell the server too, or messages read in an open thread come back as unread after a reopen
        fetchNui("phone:mark-read", { dealer }, {});
    }

    function ensureContact(id: string, name?: string, kind?: Contact["kind"]): Contact {
        const found = contacts.value.find((entry) => entry.id === id);
        if (found) return found;
        const number = isSms(id) ? formatNumber(id.slice(4)) : "";
        contacts.value.push({
            id, kind: kind ?? (isSms(id) ? "player" : "dealer"), name: name || number || id, number,
            saved: false, unread: 0, last: "", lastAt: 0, blocked: false,
        });
        return contacts.value[contacts.value.length - 1];
    }

    function touch(id: string, text: string) {
        const entry = contacts.value.find((contact) => contact.id === id);
        if (!entry) return;
        entry.last = text;
        entry.lastAt = nowSeconds();
    }

    function replaceContacts(list: Contact[]) {
        const kept = contacts.value.filter((entry) => !entry.saved && entry.last === "" && !entry.unread && !list.some((next) => next.id === entry.id));
        contacts.value = [...list, ...kept];
    }

    async function loadThread(dealer: string) {
        const sms = isSms(dealer);
        const response = await fetchNui<{ messages: PhoneMessage[]; replies: Reply[]; blocked?: boolean }>(
            "phone:get-thread", { dealer }, { messages: threads.value[dealer] ?? [], replies: sms ? [] : mockReplies });
        if (!response.success || !response.data) return;

        const list = asList<PhoneMessage>(response.data.messages);
        if (sms) {
            list.forEach((message) => { if (message.from === "me") message.status = message.status ?? "sent"; });
        } else {
            let lastAnswer = -1;
            list.forEach((message, index) => { if (message.from === "them") lastAnswer = index; });
            list.forEach((message, index) => {
                if (message.from === "me") message.status = index < lastAnswer ? "read" : response.data?.blocked ? "sent" : "delivered";
            });
        }
        threads.value[dealer] = list;
        replies.value[dealer] = sms ? [] : asList<Reply>(response.data.replies);
        // phone:get-thread already marked these read on the server
        const contact = contacts.value.find((entry) => entry.id === dealer);
        if (contact) contact.unread = 0;
    }

    function push(dealer: string, message: PhoneMessage) {
        threads.value[dealer] = [...(threads.value[dealer] ?? []), message].slice(-30);
    }

    async function send(dealer: string, payload: { text?: string; reply?: string; amount?: number; price?: number; item?: string }, shown: string) {
        const message: PhoneMessage = { from: "me", text: shown, status: "pending" };
        ensureContact(dealer);
        push(dealer, message);
        touch(dealer, shown);
        const response = await fetchNui<{ status?: MessageStatus }>("phone:send", { dealer, ...payload }, { status: isSms(dealer) ? "sent" : "delivered" });

        const stored = (threads.value[dealer] ?? []).find((entry) => entry.status === "pending" && entry.text === shown);
        if (stored && response.success) stored.status = response.data?.status ?? "sent";

        if (!isNative) {
            if (isSms(dealer)) {
                setTimeout(() => { if (stored) stored.status = "delivered"; }, 600);
                setTimeout(() => markThreadRead(dealer), 1400);
                setTimeout(() => receive({ dealer, from: "them", text: "who's this?" }), 2400);
            } else {
                setTimeout(() => receive({ dealer, from: "them", text: "No way. $1100, last price." }), 1000);
            }
        }
    }

    async function saveContact(name: string, number: string): Promise<{ id?: string; error?: string }> {
        const response = await fetchNui<{ contacts: Contact[]; id: string }>("phone:contact-save", { name, number }, isNative ? undefined : mockSave(name, number));
        if (!response.success || !response.data) return { error: response.error ?? "Could not save the contact." };
        replaceContacts(toContacts(response.data.contacts));
        return { id: response.data.id };
    }

    async function deleteContact(number: string) {
        const response = await fetchNui<{ contacts: Contact[] }>("phone:contact-delete", { number }, isNative ? undefined : mockDelete(number));
        if (!response.success || !response.data) return response.error ?? "Could not delete the contact.";
        replaceContacts(toContacts(response.data.contacts));
        return null;
    }

    async function resolve(number: string): Promise<{ id?: string; error?: string }> {
        const response = await fetchNui<{ id: string; name: string; kind: Contact["kind"] }>("phone:resolve", { number }, isNative ? undefined : mockResolve(number));
        if (!response.success || !response.data?.id) return { error: response.error ?? "That number is not available." };
        const { id, name, kind } = response.data;
        ensureContact(id, name, kind === "dealer" || kind === "player" ? kind : undefined);
        return { id };
    }

    function mockResolve(number: string) {
        const digits = onlyDigits(number);
        const dealer = mockDealers.find((entry) => onlyDigits(entry.number) === digits);
        if (dealer) return { id: dealer.id, name: dealer.name, kind: "dealer" as const };
        const known = contacts.value.find((entry) => onlyDigits(entry.number) === digits);
        return { id: known?.id ?? `sms:${digits}`, name: known?.name ?? formatNumber(digits), kind: "player" as const };
    }

    function mockSave(name: string, number: string) {
        const digits = onlyDigits(number);
        const dealer = mockDealers.find((entry) => onlyDigits(entry.number) === digits);
        const id = dealer?.id ?? `sms:${digits}`;
        const list = contacts.value.map((entry) => ({ ...entry }));
        const found = list.find((entry) => entry.id === id);
        if (found) Object.assign(found, { name, saved: true });
        else list.push({ ...(dealer ?? { id, kind: "player" as const, number: formatNumber(digits), unread: 0, last: "", blocked: false }), name, saved: true });
        return { contacts: list, id };
    }

    function mockDelete(number: string) {
        const digits = onlyDigits(number);
        const list = contacts.value.map((entry) => ({ ...entry }));
        const found = list.find((entry) => entry.saved && onlyDigits(entry.number) === digits);
        if (found) {
            found.saved = false;
            found.name = mockDealers.find((entry) => entry.id === found.id)?.name ?? formatNumber(digits);
        }
        return { contacts: list.filter((entry) => entry.saved || entry.last !== "" || entry.unread > 0) };
    }

    function close() {
        if (!open.value) return;
        open.value = false;
        fetchNui("phone:close");
    }

    let typing = false;
    function setTyping(on: boolean) {
        if (typing === on) return;
        typing = on;
        fetchNui("phone:typing", { typing: on });
    }

    function applySetup(setup: any) {
        const known = !!setup && typeof setup === "object";
        setupDone.value = known ? setup.done !== false : true;
        locked.value = setupDone.value && known && setup.locked === true;
        hasPin.value = known && setup.hasPin === true;
        wallpaper.value = toWallpaperId(known ? setup.wallpaper : null);
        setLockout(known ? Number(setup.lockSeconds) || 0 : 0);
    }

    function applyOpen(payload: any) {
        brand.value = payload?.brand ?? "HYPE";
        signal.value = Number(payload?.signal ?? 4);
        vpn.value = false;
        applyVpn(payload?.vpn);
        battery.value = Number(payload?.battery ?? 100);
        sim.value = typeof payload?.sim === "string" ? payload.sim : null;
        simLevel.value = toSimLevel(payload?.simLevel);
        const nextSerial = typeof payload?.serial === "string" ? payload.serial : null;
        if (nextSerial !== serial.value) {
            threads.value = {};
            replies.value = {};
            typingDealers.value = {};
            pin.value = null;
        }
        serial.value = nextSerial;
        profile.value = {
            name: typeof payload?.profile?.name === "string" ? payload.profile.name : null,
            color: typeof payload?.profile?.color === "string" ? payload.profile.color : null,
        };
        contacts.value = toContacts(payload?.contacts);
        applySetup(payload?.setup);
        open.value = true;
    }

    onNuiMessage("phone:open", applyOpen);

    function mockUsable() {
        if (isNative) return;
        if (!contacts.value.length) contacts.value = mockContacts.map((entry) => ({ ...entry }));
    }

    async function completeSetup(next: { name: string | null; color: string | null; pin: string | null; wallpaper: string }) {
        const response = await fetchNui<{ profile: PhoneProfile }>("phone:setup", next, { profile: { name: next.name, color: next.color } });
        if (!response.success) return response.error ?? "Could not finish the setup.";
        const saved = response.data?.profile;
        profile.value = { name: saved?.name || null, color: saved?.color || null };
        hasPin.value = !!next.pin;
        if (!isNative) mockPin = next.pin;
        wallpaper.value = toWallpaperId(next.wallpaper);
        locked.value = false;
        setupDone.value = true;
        mockUsable();
        return null;
    }

    let mockFails = 0;
    let mockPin: string | null = previewLocked ? MOCK_PIN : null;
    function mockUnlock(pin: string): UnlockResult {
        if (lockSeconds.value > 0) return { unlocked: false, lockSeconds: lockSeconds.value };
        if (pin === mockPin) {
            mockFails = 0;
            return { unlocked: true };
        }
        mockFails += 1;
        if (mockFails >= 5) {
            mockFails = 0;
            return { unlocked: false, attemptsLeft: 0, lockSeconds: 60 };
        }
        return { unlocked: false, attemptsLeft: 5 - mockFails };
    }

    async function unlock(pin: string): Promise<UnlockResult> {
        const response = await fetchNui<UnlockResult>("phone:unlock", { pin }, isNative ? undefined : mockUnlock(pin));
        if (!response.success || !response.data) return { unlocked: false, error: response.error ?? "Could not unlock." };
        const result = response.data;
        if (result.unlocked === true) {
            locked.value = false;
            setLockout(0);
            mockUsable();
            return { unlocked: true };
        }
        const seconds = Number(result.lockSeconds) || 0;
        if (seconds > 0) setLockout(seconds);
        const left = result.attemptsLeft === undefined || result.attemptsLeft === null ? undefined : Number(result.attemptsLeft);
        return { unlocked: false, attemptsLeft: Number.isFinite(left) ? left : undefined, lockSeconds: seconds || undefined };
    }

    async function changePin(current: string | null, next: string | null) {
        if (!isNative) {
            if (hasPin.value && current !== mockPin) return "Wrong PIN.";
            mockPin = next;
        }
        const response = await fetchNui<{ hasPin: boolean }>("phone:pin", { current, pin: next }, { hasPin: next !== null });
        if (!response.success) return response.error ?? "Could not change the PIN.";
        hasPin.value = typeof response.data?.hasPin === "boolean" ? response.data.hasPin : next !== null;
        return null;
    }

    async function setWallpaper(id: string) {
        const previous = wallpaper.value;
        wallpaper.value = toWallpaperId(id);
        const response = await fetchNui<{ wallpaper: string }>("phone:wallpaper", { id }, { wallpaper: id });
        if (!response.success) {
            wallpaper.value = previous;
            return response.error ?? "Could not change the wallpaper.";
        }
        wallpaper.value = toWallpaperId(response.data?.wallpaper ?? id);
        return null;
    }

    async function resetPhone() {
        const response = await fetchNui("phone:reset", {}, {});
        if (!response.success) return response.error ?? "Could not reset the phone.";
        if (!isNative) {
            applyOpen({
                brand: brand.value, signal: signal.value, battery: battery.value, sim: sim.value, simLevel: simLevel.value,
                vpn: { on: false, seconds: vpnPlan.value.seconds, price: vpnPlan.value.price, hours: vpnPlan.value.hours },
                serial: Math.random().toString(36).slice(2, 12).toUpperCase(), profile: null, contacts: [],
                setup: { done: false, locked: false, hasPin: false, wallpaper: defaultWallpaper, lockSeconds: 0 },
            });
            mockPin = null;
        }
        return null;
    }

    async function setVpn(on: boolean) {
        const response = await fetchNui("phone:vpn", { on }, { ...vpnPlan.value, on });
        if (!response.success) return response.error ?? "Failed.";
        applyVpn(response.data);
        return null;
    }

    async function buyVpn() {
        const plan = vpnPlan.value;
        const response = await fetchNui("phone:vpn-buy", {}, { ...plan, on: true, seconds: plan.seconds + plan.hours * 3600 });
        if (!response.success) return response.error ?? "Failed.";
        applyVpn(response.data);
        return null;
    }

    onNuiMessage("phone:vpn", applyVpn);

    const recents = ref<RecentCall[]>([]);

    async function loadRecents() {
        const at = Math.floor(Date.now() / 1000);
        const response = await fetchNui<{ calls: RecentCall[] }>("phone:recents", {}, {
            calls: [
                { id: 5, number: "555-2231", outcome: "missed", at: at - 120 },
                { id: 4, number: "555-6610", outcome: "out_answered", duration: 83, at: at - 300 },
                { id: 3, number: "555-0143", dealer: "tony", name: "Tony", outcome: "no_answer", at: at - 600 },
                { id: 2, number: "555-8812", outcome: "unknown", at: at - 7200 },
                { id: 1, number: "555-0199", dealer: "vincent", name: "Vincent", outcome: "no_answer", at: at - 90000 },
            ],
        });
        if (response.success && response.data) recents.value = asList<RecentCall>(response.data.calls);
    }

    async function call(target: { dealer?: string; number?: string }): Promise<{ seconds?: number; dealer?: string; call?: number; number?: string; busy?: boolean; unknown?: boolean; error?: string }> {
        const typed = onlyDigits(target.number);
        const known = target.dealer || !typed ? undefined : contacts.value.find((entry) => onlyDigits(entry.number) === typed);
        const match = target.dealer ?? (known?.kind === "dealer" ? known.id : undefined);
        const response = await fetchNui<{ seconds?: number; dealer?: string; call?: number; number?: string; busy?: boolean; unknown?: boolean }>(
            "phone:call", target, match ? { seconds: 5, dealer: match } : known ? { call: Date.now() % 100000, number: known.number } : { unknown: true });
        if (!response.success || !response.data) return { error: response.error ?? "Call failed." };
        if (response.data.unknown) return { unknown: true };
        if (response.data.busy) return { busy: true };
        if (response.data.call) return { call: response.data.call, number: response.data.number };
        const dealer = response.data.dealer ?? match ?? "";
        response.data.seconds = response.data.seconds ?? 5;

        if (!isNative && dealer) {
            setTimeout(() => receive({ dealer, from: "them", text: "Don't call me on this. Phones are tapped. Text." }), ((response.data.seconds ?? 5) + 1.5) * 1000);
        }
        return { seconds: response.data.seconds, dealer };
    }

    async function rate(dealer: string, stars: number) {
        const contact = contacts.value.find((entry) => entry.id === dealer);
        const response = await fetchNui<{ rating: { score: number; votes: number } }>("phone:rate", { dealer, stars }, {
            rating: { score: contact?.rating?.score ?? 3, votes: (contact?.rating?.votes ?? 0) + 1 },
        });
        if (!response.success) return response.error ?? "Failed.";
        if (contact) {
            contact.canRate = false;
            if (response.data?.rating) contact.rating = response.data.rating;
        }
        return null;
    }

    async function loadWallet() {
        const response = await fetchNui<WalletAccount[]>("phone:wallet", {}, [
            { id: "cash", amount: 2450 },
            { id: "bank", amount: 18320 },
            { id: "black_money", amount: 900 },
        ]);
        if (response.success) wallet.value = asList<WalletAccount>(response.data);
    }

    function route() {
        fetchNui("phone:route");
    }

    onNuiMessage("phone:hardware", (payload) => {
        if (payload?.battery !== undefined && payload?.battery !== null) battery.value = Number(payload.battery);
        sim.value = typeof payload?.sim === "string" ? payload.sim : null;
        simLevel.value = toSimLevel(payload?.simLevel);
    });

    async function saveProfile(next: PhoneProfile) {
        const response = await fetchNui<PhoneProfile>("phone:profile", next, next);
        if (!response.success) return response.error ?? "Could not save.";
        profile.value = { name: response.data?.name || null, color: response.data?.color || null };
        return null;
    }

    async function eject(part: "sim" | "battery") {
        const response = await fetchNui("phone:eject", { part }, {});
        if (!isNative && response.success) {
            if (part === "sim") { sim.value = null; simLevel.value = null; }
            else open.value = false;
        }
        return response.success ? null : response.error ?? "Failed.";
    }

    onNuiMessage("phone:route-line", (payload) => {
        routeLine.value = asList<{ x: number; y: number }>(payload?.points);
    });

    onNuiMessage("phone:gps", (payload) => {
        gps.value = payload?.deal ? payload.deal : null;
        if (payload?.player) position.value = payload.player;
    });

    onNuiMessage("phone:signal", (payload) => {
        signal.value = Number(payload?.bars ?? 4);
    });

    onNuiMessage("phone:close", () => {
        open.value = false;
    });

    function receive(payload: any) {
        const id = typeof payload?.dealer === "string" && payload.dealer !== "" ? payload.dealer : null;
        if (!id) return;
        const mine = payload.from === "me";
        const text = String(payload.text ?? "");
        const contact = ensureContact(id, typeof payload.name === "string" ? payload.name : undefined);

        if (!mine) {
            if (!isSms(id)) {
                markThreadRead(id);
                setDealerTyping(id, false);
            }
            incoming.value = { dealer: id, name: contact.name, text, at: Date.now() };
        }
        push(id, { from: mine ? "me" : "them", text });

        if (!isSms(id) && Array.isArray(payload.replies)) replies.value[id] = payload.replies;

        touch(id, text);
        if (!mine) contact.unread += 1;
    }

    onNuiMessage("phone:message", receive);

    onNuiMessage("phone:contacts", (payload) => {
        replaceContacts(toContacts(payload?.contacts));
    });

    return { setupDone, locked, hasPin, wallpaper, lockSeconds, completeSetup, unlock, changePin, setWallpaper, resetPhone, open, brand, signal, vpn, vpnPlan, buyVpn, typingDealers, rate, call, recents, loadRecents, incoming, battery, sim, simLevel, serial, profile, saveProfile, eject, gps, pin, position, routeLine, wallet, setVpn, loadWallet, route, contacts, threads, replies, loadThread, send, close, markRead, setTyping, saveContact, deleteContact, resolve };
});
