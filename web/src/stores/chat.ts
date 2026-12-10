import { defineStore } from "pinia";
import { computed, ref } from "vue";
import { asList, fetchNui, isNative, onNuiMessage, type NuiResponse } from "@/utils/nui";
import { usePhoneStore } from "@/stores/phone";

export interface ChatChannel {
    channel: string;
    kind: "room" | "dm";
    id?: number;
    name: string;
    fixed?: boolean;
    owner?: boolean;
    locked?: boolean;
    unread: number;
    last?: string;
    lastKind?: string;
    lastId?: number;
}

export interface ChatMessage {
    id: number;
    from: string;
    me: boolean;
    status?: "sent" | "delivered" | "read";
    kind: "text" | "location";
    text: string;
    x?: number;
    y?: number;
    at: number;
}

export interface DiscoverRoom {
    id: number;
    name: string;
    members: number;
    locked: boolean;
    joined: boolean;
}

export interface Listing {
    id: number;
    seller: string;
    mine: boolean;
    title: string;
    price: number;
    description: string;
    hours: number;
}

export interface RoomMembers {
    members: { username: string; owner: boolean }[];
    count: number;
    owner: boolean;
    fixed: boolean;
}

const now = () => Math.floor(Date.now() / 1000);

const mockChannels: ChatChannel[] = [
    { channel: "room:1", kind: "room", id: 1, name: "market", fixed: true, unread: 3, last: "anyone got a grinder?" },
    { channel: "room:2", kind: "room", id: 2, name: "eastside", owner: true, locked: true, unread: 0, last: "meet at the docks" },
    { channel: "dm:smokey", kind: "dm", name: "smokey", unread: 1, last: "still selling?" },
];

const mockMessages: Record<string, ChatMessage[]> = {
    "room:1": [
        { id: 1, from: "smokey", me: false, kind: "text", text: "anyone got a grinder?", at: now() - 900 },
        { id: 2, from: "ghost", me: true, status: "delivered", kind: "text", text: "got 2, check my listing", at: now() - 600 },
        { id: 3, from: "lilwayne", me: false, kind: "text", text: "how much for 10 joints", at: now() - 120 },
    ],
    "dm:smokey": [
        { id: 4, from: "smokey", me: false, kind: "text", text: "still selling?", at: now() - 300 },
        { id: 5, from: "ghost", me: true, status: "read", kind: "location", text: "location", x: 87.4, y: -1959.2, at: now() - 200 },
        { id: 6, from: "ghost", me: true, status: "sent", kind: "text", text: "come alone", at: now() - 100 },
    ],
};

export const useChatStore = defineStore("chat", () => {
    const phone = usePhoneStore();

    const loaded = ref(false);
    const enabled = ref(true);
    const username = ref<string | null>(null);
    const channels = ref<ChatChannel[]>([]);
    const messages = ref<Record<string, ChatMessage[]>>({});
    const active = ref<string | null>(null);
    const removed = ref<string | null>(null);
    let serial: string | null = null;

    const unreadTotal = computed(() => channels.value.reduce((sum, entry) => sum + (entry.unread || 0), 0));

    function request<T>(action: string, args: unknown[] = [], mock?: T): Promise<NuiResponse<T>> {
        return fetchNui<T>("chat:request", { action, args }, mock);
    }

    async function load() {
        if (serial !== phone.serial) {
            serial = phone.serial;
            messages.value = {};
            active.value = null;
            username.value = null;
            channels.value = [];
            removed.value = null;
            loaded.value = false;
        }

        const response = await request<{ enabled: boolean; account: { username: string } | false; channels: ChatChannel[] }>("state", [], {
            enabled: true,
            account: { username: "ghost" },
            channels: mockChannels,
        });
        if (!response.success || !response.data) return;

        enabled.value = response.data.enabled !== false;
        username.value = response.data.account ? response.data.account.username : null;
        channels.value = asList<ChatChannel>(response.data.channels);
        loaded.value = true;
    }

    async function register(code: string, name: string) {
        const response = await request<{ username: string }>("register", [code, name], { username: name });
        if (!response.success) return response.error ?? "Failed.";
        await load();
        return null;
    }

    async function openChannel(channel: string) {
        active.value = channel;
        removed.value = null;
        const response = await request<{ messages: ChatMessage[] }>("history", [channel], { messages: mockMessages[channel] ?? [] });
        if (!response.success || !response.data) return response.error ?? "Failed.";

        messages.value[channel] = asList<ChatMessage>(response.data.messages);
        const entry = channels.value.find((item) => item.channel === channel);
        if (entry) entry.unread = 0;
        return null;
    }

    function closeChannel() {
        active.value = null;
    }

    function push(channel: string, message: ChatMessage) {
        const list = messages.value[channel];
        if (list && !list.some((item) => item.id === message.id)) messages.value[channel] = [...list, message].slice(-100);
    }

    async function send(channel: string, payload: { text?: string; location?: boolean }) {
        const response = await request<{ id: number }>("send", [channel, payload], { id: Date.now() });
        if (!response.success) return response.error ?? "Failed.";

        if (!isNative) {
            onMessage({
                channel,
                message: {
                    id: response.data?.id ?? Date.now(), from: username.value ?? "me", me: true, status: channel.startsWith("dm:") ? "sent" : "delivered",
                    kind: payload.location ? "location" : "text", text: payload.text ?? "location",
                    x: payload.location ? 120 : undefined, y: payload.location ? -1500 : undefined, at: now(),
                },
            });
        }
        return null;
    }

    function onMessage(payload: any) {
        const channel = typeof payload?.channel === "string" ? payload.channel : null;
        const message = payload?.message as ChatMessage | undefined;
        if (!channel || !message) return;

        push(channel, message);

        const entry = channels.value.find((item) => item.channel === channel);
        if (!entry) {
            load();
            return;
        }

        entry.last = message.text;
        entry.lastKind = message.kind;
        entry.lastId = message.id;
        channels.value = [entry, ...channels.value.filter((item) => item !== entry)];

        if (active.value === channel) request("read", [channel, message.id], true);
        else if (!message.me) entry.unread += 1;
    }

    onNuiMessage("phone:chat-message", onMessage);

    const rank = { sent: 0, delivered: 1, read: 2 } as const;
    onNuiMessage("phone:chat-receipt", (payload) => {
        const list = typeof payload?.channel === "string" ? messages.value[payload.channel] : undefined;
        if (!list) return;

        const upgrade = (status: "delivered" | "read", id: unknown) => {
            if (typeof id !== "number") return;
            for (const message of list) {
                if (message.me && message.id <= id && rank[message.status ?? "sent"] < rank[status]) message.status = status;
            }
        };
        upgrade("delivered", payload.delivered);
        upgrade("read", payload.read);
    });

    onNuiMessage("phone:chat-room-removed", (payload) => {
        const channel = `room:${payload?.id}`;
        channels.value = channels.value.filter((item) => item.channel !== channel);
        delete messages.value[channel];
        if (active.value === channel) {
            active.value = null;
            removed.value = channel;
        }
    });

    async function discover() {
        const response = await request<{ rooms: DiscoverRoom[] }>("discover", [], {
            rooms: [
                { id: 2, name: "eastside", members: 8, locked: true, joined: true },
                { id: 3, name: "vinewood plugs", members: 5, locked: false, joined: false },
                { id: 4, name: "night shift", members: 2, locked: true, joined: false },
            ],
        });
        return response.success && response.data ? asList<DiscoverRoom>(response.data.rooms) : [];
    }

    async function createRoom(name: string, password: string) {
        const response = await request<{ channel: string }>("room-create", [name, password], { channel: "room:9" });
        if (!response.success || !response.data) return { error: response.error ?? "Failed." };
        await load();
        return { channel: response.data.channel };
    }

    async function joinRoom(id: number, password?: string) {
        const response = await request<{ channel: string }>("room-join", [id, password ?? null], { channel: `room:${id}` });
        if (!response.success || !response.data) return { error: response.error ?? "Failed." };
        await load();
        return { channel: response.data.channel };
    }

    async function leaveRoom(id: number) {
        const response = await request("room-leave", [id], {});
        if (!response.success) return response.error ?? "Failed.";
        channels.value = channels.value.filter((item) => item.channel !== `room:${id}`);
        return null;
    }

    async function kick(id: number, name: string) {
        const response = await request("room-kick", [id, name], {});
        return response.success ? null : response.error ?? "Failed.";
    }

    async function members(id: number) {
        const response = await request<RoomMembers>("room-members", [id], {
            members: [{ username: "ghost", owner: true }, { username: "smokey", owner: false }, { username: "lilwayne", owner: false }],
            count: 3, owner: true, fixed: false,
        });
        return response.success && response.data ? { ...response.data, members: asList(response.data.members) } as RoomMembers : null;
    }

    async function listings() {
        const response = await request<{ listings: Listing[]; max: number }>("listings", [], {
            listings: [
                { id: 1, seller: "smokey", mine: false, title: "10x Joint, fresh", price: 900, description: "Vespucci, after dark. DM me.", hours: 20 },
                { id: 2, seller: "ghost", mine: true, title: "Grinder", price: 150, description: "", hours: 3 },
            ],
            max: 5,
        });
        return response.success && response.data ? asList<Listing>(response.data.listings) : [];
    }

    async function createListing(title: string, price: number, description: string) {
        const response = await request("listing-create", [title, price, description], { id: 9 });
        return response.success ? null : response.error ?? "Failed.";
    }

    async function deleteListing(id: number) {
        const response = await request("listing-delete", [id], {});
        return response.success ? null : response.error ?? "Failed.";
    }

    function routeTo(message: ChatMessage) {
        if (message.x === undefined || message.y === undefined) return;
        fetchNui("chat:waypoint", { x: message.x, y: message.y });
        phone.pin = { x: message.x, y: message.y, label: message.from };
    }

    return {
        loaded, enabled, username, channels, messages, active, removed, unreadTotal,
        load, register, openChannel, closeChannel, send, discover, createRoom, joinRoom, leaveRoom, kick, members,
        listings, createListing, deleteListing, routeTo,
    };
});
