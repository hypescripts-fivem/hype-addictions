<template>
    <div class="hs">
        <header class="bar">
            <button type="button" class="icon-btn" aria-label="Back" @click="back() || emit('back')"><ArrowLeft class="size-4" /></button>

            <template v-if="screen === 'chat' && current">
                <span class="avatar small" :style="{ background: colour(current.name) }">
                    <Hash v-if="current.kind === 'room'" class="size-3" />
                    <template v-else>{{ current.name.charAt(0).toUpperCase() }}</template>
                </span>
                <h2 class="min-w-0 flex-1 truncate">{{ current.kind === "room" ? current.name : "@" + current.name }}</h2>
                <button v-if="current.kind === 'room'" type="button" class="icon-btn" aria-label="Room info" @click="openMembers">
                    <Info class="size-4" />
                </button>
            </template>

            <template v-else>
                <h2 class="flex-1 truncate">{{ title }}</h2>
                <template v-if="screen === 'tabs' && chat.username">
                    <button v-if="tab === 'rooms'" type="button" class="icon-btn" aria-label="Find rooms" @click="openDiscover"><Compass class="size-4" /></button>
                    <button v-if="tab === 'rooms'" type="button" class="icon-btn" aria-label="New room" @click="go('create-room')"><Plus class="size-4" /></button>
                    <button v-if="tab === 'market'" type="button" class="icon-btn" aria-label="New listing" @click="go('create-listing')"><Plus class="size-4" /></button>
                </template>
            </template>
        </header>

        <p v-if="error" class="error">{{ error }}</p>

        <div v-if="!chat.loaded" class="center"><LoaderCircle class="size-5 animate-spin opacity-60" /></div>
        <div v-else-if="!chat.enabled" class="center">
            <WifiOff class="size-8 opacity-50" />
            <p class="mt-2 text-[12px] font-semibold">HSChat is offline</p>
            <p class="mt-1 text-[10px] opacity-60">Try again later.</p>
        </div>

        <form v-else-if="!chat.username" class="form" @submit.prevent="register">
            <div class="logo"><MessagesSquare class="size-7" /></div>
            <p class="text-center text-[14px] font-bold">HSChat</p>
            <p class="-mt-1 text-center text-[10px] leading-snug opacity-60">Invite only. Enter your referral code and pick a username.</p>
            <label class="field-label">Referral code
                <input v-model="code" class="input uppercase" maxlength="12" placeholder="HS-XXXXX" @focus="typing(true)" @blur="typing(false)" />
            </label>
            <label class="field-label">Username
                <input v-model="name" class="input" maxlength="24" placeholder="letters, digits, _" @focus="typing(true)" @blur="typing(false)" />
            </label>
            <button type="submit" class="primary" :disabled="busy || !code.trim() || !name.trim()">Join HSChat</button>
            <p class="text-center text-[9px] opacity-50">The account belongs to this phone.</p>
        </form>

        <template v-else-if="screen === 'tabs'">
            <div class="scroll">
                <template v-if="tab === 'rooms' || tab === 'chats'">
                    <p v-if="!tabChannels.length" class="empty">
                        {{ tab === "rooms" ? "No rooms yet. Find one with the compass." : "No chats yet. Tap a name in a room or a listing." }}
                    </p>
                    <button v-for="entry in tabChannels" :key="entry.channel" type="button" class="row" @click="openChat(entry.channel)">
                        <span class="avatar" :style="{ background: colour(entry.name) }">
                            <Hash v-if="entry.kind === 'room'" class="size-4" />
                            <template v-else>{{ entry.name.charAt(0).toUpperCase() }}</template>
                        </span>
                        <span class="min-w-0 flex-1 text-left">
                            <span class="flex items-center gap-1 text-[12px] font-semibold">
                                <span class="truncate">{{ entry.kind === "room" ? entry.name : "@" + entry.name }}</span>
                                <Lock v-if="entry.locked" class="size-3 flex-none opacity-60" />
                                <Pin v-if="entry.fixed" class="size-3 flex-none opacity-60" />
                            </span>
                            <span class="block truncate text-[10px] opacity-60">{{ preview(entry) }}</span>
                        </span>
                        <span v-if="entry.unread" class="count">{{ entry.unread }}</span>
                    </button>
                </template>

                <template v-else-if="tab === 'market'">
                    <p v-if="!market.length" class="empty">No listings. Post the first one with +.</p>
                    <article v-for="listing in market" :key="listing.id" class="listing">
                        <div class="flex items-start gap-2">
                            <p class="min-w-0 flex-1 text-[12px] font-semibold leading-tight">{{ listing.title }}</p>
                            <span class="price">${{ listing.price.toLocaleString() }}</span>
                        </div>
                        <p v-if="listing.description" class="mt-1 text-[10px] leading-snug opacity-75">{{ listing.description }}</p>
                        <div class="mt-1.5 flex items-center gap-2 text-[9px] opacity-60">
                            <span>@{{ listing.seller }}</span>
                            <span class="flex items-center gap-0.5"><Clock class="size-2.5" /> {{ listing.hours }}h</span>
                            <button v-if="listing.mine" type="button" class="ml-auto link danger" @click="removeListing(listing.id)">Delete</button>
                            <button v-else type="button" class="ml-auto link" @click="messageSeller(listing)">Message</button>
                        </div>
                    </article>
                </template>

                <div v-else class="flex flex-col items-center gap-2 px-4 pt-6 text-center">
                    <span class="avatar big" :style="{ background: colour(chat.username) }">{{ chat.username.charAt(0).toUpperCase() }}</span>
                    <p class="text-[14px] font-bold">@{{ chat.username }}</p>
                    <p class="text-[10px] leading-snug opacity-60">This account lives on this phone. Whoever has the phone has the account.</p>
                    <div class="mt-2 flex w-full items-center gap-2 rounded-xl bg-white/5 px-3 py-2 text-left text-[10px]">
                        <ShieldCheck v-if="phone.vpn" class="size-4 flex-none text-[#81c995]" />
                        <ShieldAlert v-else class="size-4 flex-none text-[#f28b82]" />
                        <span>{{ phone.vpn ? "VPN on: your messages can't be traced." : "VPN off: your messages can be traced." }}</span>
                    </div>
                </div>
            </div>

            <nav class="tabs">
                <button v-for="entry in tabs" :key="entry.id" type="button" :class="['tab', { on: tab === entry.id }]" @click="selectTab(entry.id)">
                    <span class="relative">
                        <component :is="entry.icon" class="size-4" />
                        <span v-if="entry.unread" class="dot" />
                    </span>
                    <span>{{ entry.label }}</span>
                </button>
            </nav>
        </template>

        <template v-else-if="screen === 'chat' && current">
            <div v-if="!phone.vpn" class="warn"><ShieldAlert class="size-3 flex-none" /> VPN off: messages can be traced</div>

            <div ref="listEl" class="scroll messages">
                <p v-if="!thread.length" class="empty">No messages yet.</p>
                <div v-for="message in thread" :key="message.id" :class="['msg', message.me ? 'me' : 'them']">
                    <button
                        v-if="current.kind === 'room' && !message.me"
                        type="button"
                        class="author"
                        :style="{ color: colour(message.from) }"
                        @click="openDm(message.from)"
                    >
                        @{{ message.from }}
                    </button>
                    <button v-if="message.kind === 'location'" type="button" class="bubble location" @click="routeTo(message)">
                        <MapPin class="size-4 flex-none" />
                        <span class="text-left leading-tight">
                            <span class="block font-semibold">Shared location</span>
                            <span class="block text-[9px] opacity-75">Tap for GPS</span>
                        </span>
                    </button>
                    <div v-else class="bubble">{{ message.text }}</div>
                    <span class="time">
                        {{ time(message.at) }}
                        <MessageTicks v-if="message.me" :status="message.status ?? 'delivered'" />
                    </span>
                </div>
            </div>

            <form class="composer" @submit.prevent="sendText">
                <button
                    v-if="current.kind === 'dm'"
                    type="button"
                    class="icon-btn"
                    :disabled="!canSend || busy"
                    aria-label="Send location"
                    @click="sendLocation"
                >
                    <MapPin class="size-4" />
                </button>
                <input
                    ref="inputEl"
                    v-model="draft"
                    class="input flex-1 rounded-full"
                    maxlength="200"
                    :placeholder="!phone.sim ? 'No SIM card' : phone.signal === 0 ? 'No service' : 'Message'"
                    @focus="typing(true)"
                    @blur="typing(false)"
                />
                <button type="submit" class="send" :disabled="!canSend || busy || !draft.trim()" aria-label="Send"><SendHorizontal class="size-3.5" /></button>
            </form>
        </template>

        <div v-else-if="screen === 'discover'" class="scroll">
            <p v-if="!found.length" class="empty">No rooms to join. Create one with +.</p>
            <div v-for="room in found" :key="room.id" class="row">
                <span class="avatar" :style="{ background: colour(room.name) }"><Hash class="size-4" /></span>
                <span class="min-w-0 flex-1">
                    <span class="flex items-center gap-1 text-[12px] font-semibold">
                        <span class="truncate">{{ room.name }}</span>
                        <Lock v-if="room.locked" class="size-3 flex-none opacity-60" />
                    </span>
                    <span class="flex items-center gap-1 text-[10px] opacity-60"><Users class="size-2.5" /> {{ room.members }}</span>
                </span>
                <button v-if="room.joined" type="button" class="small-btn" @click="openChat(`room:${room.id}`)">Open</button>
                <button v-else type="button" class="small-btn" :disabled="busy" @click="join(room)">Join</button>
            </div>

            <form v-if="joining" class="mx-2 mt-2 flex items-center gap-1.5 rounded-xl bg-white/5 p-2" @submit.prevent="join(joining, true)">
                <Lock class="size-3.5 flex-none opacity-70" />
                <input v-model="password" class="input flex-1" type="password" maxlength="32" placeholder="Room password" @focus="typing(true)" @blur="typing(false)" />
                <button type="submit" class="small-btn" :disabled="busy || !password">Join</button>
            </form>
        </div>

        <form v-else-if="screen === 'create-room'" class="form" @submit.prevent="createRoom">
            <label class="field-label">Room name
                <input v-model="roomName" class="input" maxlength="24" placeholder="3-24 characters" @focus="typing(true)" @blur="typing(false)" />
            </label>
            <label class="field-label">Password (optional)
                <input v-model="password" class="input" type="password" maxlength="32" placeholder="Empty = open room" @focus="typing(true)" @blur="typing(false)" />
            </label>
            <p class="text-[9px] leading-snug opacity-50">Open rooms can be joined by anyone. With a password the room shows a lock.</p>
            <button type="submit" class="primary" :disabled="busy || roomName.trim().length < 3">Create room</button>
        </form>

        <form v-else-if="screen === 'create-listing'" class="form" @submit.prevent="createListing">
            <label class="field-label">Title
                <input v-model="listingTitle" class="input" maxlength="40" placeholder="What are you selling?" @focus="typing(true)" @blur="typing(false)" />
            </label>
            <label class="field-label">Price ($)
                <input v-model="listingPrice" class="input" type="number" min="1" placeholder="500" @focus="typing(true)" @blur="typing(false)" />
            </label>
            <label class="field-label">Description
                <textarea v-model="listingText" class="input area" maxlength="200" rows="3" placeholder="Where, when, how much…" @focus="typing(true)" @blur="typing(false)" />
            </label>
            <p class="text-[9px] leading-snug opacity-50">Buyers message you; the deal happens face to face.</p>
            <button type="submit" class="primary" :disabled="busy || !listingTitle.trim() || !(Number(listingPrice) > 0)">Post listing</button>
        </form>

        <div v-else-if="screen === 'members' && roomInfo" class="scroll">
            <p class="px-3 pt-2 text-[10px] opacity-60">{{ roomInfo.count }} members</p>
            <p v-if="roomInfo.fixed" class="empty">Everyone on HSChat is in this room.</p>
            <div v-for="member in roomInfo.members" :key="member.username" class="row">
                <span class="avatar small" :style="{ background: colour(member.username) }">{{ member.username.charAt(0).toUpperCase() }}</span>
                <span class="min-w-0 flex-1 truncate text-[12px]">@{{ member.username }}</span>
                <Crown v-if="member.owner" class="size-3.5 text-[#fdd663]" />
                <button
                    v-else-if="roomInfo.owner"
                    type="button"
                    class="icon-btn"
                    :aria-label="`Kick ${member.username}`"
                    :disabled="busy"
                    @click="kick(member.username)"
                >
                    <UserX class="size-3.5 text-[#f28b82]" />
                </button>
            </div>
            <div v-if="!roomInfo.fixed" class="p-3">
                <button type="button" class="primary danger w-full" :disabled="busy" @click="leave">
                    {{ roomInfo.owner ? "Delete room" : "Leave room" }}
                </button>
            </div>
        </div>
    </div>
</template>

<script setup lang="ts">
import { computed, nextTick, onBeforeUnmount, onMounted, ref, watch } from "vue";
import {
    ArrowLeft, Clock, Compass, Crown, Hash, Info, LoaderCircle, Lock, MapPin, MessageCircle, MessagesSquare, Pin, Plus,
    SendHorizontal, ShieldAlert, ShieldCheck, Store, UserRound, Users, UserX, WifiOff,
} from "@lucide/vue";
import { useChatStore, type ChatChannel, type ChatMessage, type DiscoverRoom, type Listing, type RoomMembers } from "@/stores/chat";
import { usePhoneStore } from "@/stores/phone";
import MessageTicks from "@/components/phone/MessageTicks.vue";

type Screen = "tabs" | "chat" | "discover" | "create-room" | "create-listing" | "members";
type Tab = "rooms" | "market" | "chats" | "me";

const emit = defineEmits<{ back: []; maps: [] }>();

const chat = useChatStore();
const phone = usePhoneStore();

const screen = ref<Screen>("tabs");
const tab = ref<Tab>("rooms");
const history = ref<Screen[]>([]);
const error = ref<string | null>(null);
const busy = ref(false);

const code = ref("");
const name = ref("");
const draft = ref("");
const password = ref("");
const roomName = ref("");
const listingTitle = ref("");
const listingPrice = ref<string | number>("");
const listingText = ref("");

const market = ref<Listing[]>([]);
const found = ref<DiscoverRoom[]>([]);
const joining = ref<DiscoverRoom | null>(null);
const roomInfo = ref<RoomMembers | null>(null);
const openedChannel = ref<string | null>(null);

const listEl = ref<HTMLElement | null>(null);
const inputEl = ref<HTMLInputElement | null>(null);

const current = computed<ChatChannel | null>(() => {
    const channel = openedChannel.value;
    if (!channel) return null;
    return chat.channels.find((entry) => entry.channel === channel)
        ?? (channel.startsWith("dm:") ? { channel, kind: "dm", name: channel.slice(3), unread: 0 } : null);
});
const thread = computed(() => (openedChannel.value ? chat.messages[openedChannel.value] ?? [] : []));
const tabChannels = computed(() => chat.channels.filter((entry) => entry.kind === (tab.value === "rooms" ? "room" : "dm")));
const canSend = computed(() => !!phone.sim && phone.signal > 0);

const tabs = computed(() => [
    { id: "rooms" as Tab, label: "Rooms", icon: Hash, unread: chat.channels.some((entry) => entry.kind === "room" && entry.unread > 0) },
    { id: "market" as Tab, label: "Market", icon: Store, unread: false },
    { id: "chats" as Tab, label: "Chats", icon: MessageCircle, unread: chat.channels.some((entry) => entry.kind === "dm" && entry.unread > 0) },
    { id: "me" as Tab, label: "Me", icon: UserRound, unread: false },
]);

const title = computed(() => {
    if (screen.value === "discover") return "Find rooms";
    if (screen.value === "create-room") return "New room";
    if (screen.value === "create-listing") return "New listing";
    if (screen.value === "members") return current.value?.name ?? "Room";
    return "HSChat";
});

const palette = ["#7c4dff", "#e8710a", "#1a73e8", "#d93025", "#188038", "#9334e6", "#007b83"];
function colour(id: string) {
    let hash = 0;
    for (const char of id) hash = (hash * 31 + char.charCodeAt(0)) >>> 0;
    return palette[hash % palette.length];
}

function time(at: number) {
    const date = new Date(at * 1000);
    return `${String(date.getHours()).padStart(2, "0")}:${String(date.getMinutes()).padStart(2, "0")}`;
}

function preview(entry: ChatChannel) {
    if (!entry.last) return entry.kind === "room" ? "No messages yet" : "";
    return entry.lastKind === "location" ? "Shared location" : entry.last;
}

function typing(on: boolean) {
    phone.setTyping(on);
}

function go(next: Screen) {
    error.value = null;
    if (next === "create-room" || next === "discover") password.value = "";
    history.value.push(screen.value);
    screen.value = next;
}

function back(): boolean {
    error.value = null;
    joining.value = null;
    if (screen.value === "tabs" || !chat.username) return false;

    if (screen.value === "chat") {
        chat.closeChannel();
        openedChannel.value = null;
    }
    screen.value = history.value.pop() ?? "tabs";
    if (screen.value === "chat" && !openedChannel.value) screen.value = "tabs";
    return true;
}

defineExpose({ back });

function scrollDown() {
    nextTick(() => {
        if (listEl.value) listEl.value.scrollTop = listEl.value.scrollHeight;
    });
}

watch(thread, scrollDown, { deep: true });

watch(() => chat.removed, (channel) => {
    if (channel && channel === openedChannel.value) {
        openedChannel.value = null;
        history.value = [];
        screen.value = "tabs";
        error.value = "You are no longer in that room.";
    }
});

async function selectTab(next: Tab) {
    tab.value = next;
    error.value = null;
    if (next === "market") market.value = await chat.listings();
}

async function register() {
    busy.value = true;
    error.value = await chat.register(code.value.trim(), name.value.trim());
    busy.value = false;
}

async function openChat(channel: string) {
    draft.value = "";
    openedChannel.value = channel;
    if (screen.value !== "chat") go("chat");
    error.value = await chat.openChannel(channel);
    scrollDown();
}

function openDm(username: string) {
    if (username === chat.username) return;
    history.value = [];
    screen.value = "tabs";
    openChat(`dm:${username}`);
}

async function sendText() {
    const channel = openedChannel.value;
    const text = draft.value.trim();
    if (!channel || !text || !canSend.value) return;

    busy.value = true;
    error.value = await chat.send(channel, { text });
    busy.value = false;
    if (!error.value) draft.value = "";
}

async function sendLocation() {
    const channel = openedChannel.value;
    if (!channel || !canSend.value) return;
    busy.value = true;
    error.value = await chat.send(channel, { location: true });
    busy.value = false;
}

function routeTo(message: ChatMessage) {
    chat.routeTo(message);
    emit("maps");
}

async function openDiscover() {
    joining.value = null;
    password.value = "";
    go("discover");
    found.value = await chat.discover();
}

async function join(room: DiscoverRoom, withPassword = false) {
    if (room.locked && !withPassword) {
        joining.value = room;
        password.value = "";
        return;
    }

    busy.value = true;
    const result = await chat.joinRoom(room.id, withPassword ? password.value : undefined);
    busy.value = false;
    password.value = "";
    if (result.error) {
        error.value = result.error;
        return;
    }

    joining.value = null;
    history.value = [];
    screen.value = "tabs";
    if (result.channel) openChat(result.channel);
}

async function createRoom() {
    busy.value = true;
    const result = await chat.createRoom(roomName.value.trim(), password.value);
    busy.value = false;
    if (result.error) {
        error.value = result.error;
        return;
    }

    roomName.value = "";
    password.value = "";
    history.value = [];
    screen.value = "tabs";
    if (result.channel) openChat(result.channel);
}

async function createListing() {
    busy.value = true;
    error.value = await chat.createListing(listingTitle.value.trim(), Number(listingPrice.value), listingText.value.trim());
    busy.value = false;
    if (error.value) return;

    listingTitle.value = "";
    listingPrice.value = "";
    listingText.value = "";
    history.value = [];
    screen.value = "tabs";
    tab.value = "market";
    market.value = await chat.listings();
}

async function removeListing(id: number) {
    error.value = await chat.deleteListing(id);
    market.value = await chat.listings();
}

async function messageSeller(listing: Listing) {
    await openChat(`dm:${listing.seller}`);
    draft.value = `Re: ${listing.title} - `;
    nextTick(() => inputEl.value?.focus());
}

async function openMembers() {
    const id = current.value?.id;
    if (!id) return;
    roomInfo.value = await chat.members(id);
    if (roomInfo.value) go("members");
}

async function kick(username: string) {
    const id = current.value?.id;
    if (!id) return;
    busy.value = true;
    error.value = await chat.kick(id, username);
    busy.value = false;
    roomInfo.value = await chat.members(id);
}

async function leave() {
    const id = current.value?.id;
    if (!id) return;
    busy.value = true;
    error.value = await chat.leaveRoom(id);
    busy.value = false;
    if (error.value) return;

    chat.closeChannel();
    openedChannel.value = null;
    history.value = [];
    screen.value = "tabs";
}

onMounted(() => chat.load());
onBeforeUnmount(() => {
    chat.closeChannel();
    phone.setTyping(false);
});
</script>

<style scoped>
.hs {
    flex: 1;
    min-height: 0;
    display: flex;
    flex-direction: column;
    background: #0f0d16;
}

.bar {
    height: 36px;
    flex: none;
    display: flex;
    align-items: center;
    gap: 6px;
    padding: 0 6px;
    background: #1b1530;
}

.bar h2 {
    font-size: 13px;
    font-weight: 700;
}

.icon-btn {
    width: 26px;
    height: 26px;
    flex: none;
    display: flex;
    align-items: center;
    justify-content: center;
    border-radius: 999px;
}

.icon-btn:hover:not(:disabled) {
    background: rgba(255, 255, 255, 0.1);
}

.icon-btn:disabled {
    opacity: 0.4;
}

.error {
    margin: 6px 8px 0;
    padding: 5px 8px;
    border-radius: 8px;
    background: rgba(242, 139, 130, 0.14);
    color: #f28b82;
    font-size: 10px;
}

.warn {
    flex: none;
    display: flex;
    align-items: center;
    gap: 4px;
    padding: 3px 8px;
    background: rgba(242, 139, 130, 0.1);
    color: #f28b82;
    font-size: 9px;
}

.center {
    flex: 1;
    display: flex;
    flex-direction: column;
    align-items: center;
    justify-content: center;
    text-align: center;
}

.scroll {
    flex: 1;
    min-height: 0;
    overflow-y: auto;
    scrollbar-width: none;
}

.scroll::-webkit-scrollbar {
    display: none;
}

.empty {
    padding: 16px;
    text-align: center;
    font-size: 11px;
    opacity: 0.55;
}

.row {
    width: 100%;
    display: flex;
    align-items: center;
    gap: 8px;
    padding: 7px 8px;
}

button.row:hover {
    background: rgba(255, 255, 255, 0.05);
}

.avatar {
    width: 30px;
    height: 30px;
    flex: none;
    border-radius: 999px;
    display: flex;
    align-items: center;
    justify-content: center;
    font-size: 13px;
    font-weight: 700;
}

.avatar.small {
    width: 24px;
    height: 24px;
    font-size: 11px;
}

.avatar.big {
    width: 56px;
    height: 56px;
    font-size: 24px;
}

.count {
    min-width: 17px;
    height: 17px;
    padding: 0 4px;
    border-radius: 999px;
    background: #7c4dff;
    font-size: 10px;
    font-weight: 700;
    line-height: 17px;
    text-align: center;
}

.tabs {
    flex: none;
    display: grid;
    grid-template-columns: repeat(4, 1fr);
    background: #1b1530;
}

.tab {
    display: flex;
    flex-direction: column;
    align-items: center;
    gap: 1px;
    padding: 5px 0 6px;
    font-size: 9px;
    opacity: 0.55;
}

.tab.on {
    opacity: 1;
    color: #b39dff;
}

.dot {
    position: absolute;
    top: -2px;
    right: -3px;
    width: 6px;
    height: 6px;
    border-radius: 999px;
    background: #ea4335;
}

.listing {
    margin: 6px 8px;
    padding: 8px 10px;
    border-radius: 12px;
    background: #1d1829;
}

.price {
    flex: none;
    color: #81c995;
    font-size: 12px;
    font-weight: 700;
}

.link {
    font-weight: 700;
    color: #b39dff;
    opacity: 1;
}

.link.danger {
    color: #f28b82;
}

.messages {
    display: flex;
    flex-direction: column;
    gap: 5px;
    padding: 8px;
}

.msg {
    max-width: 82%;
    display: flex;
    flex-direction: column;
}

.msg.them {
    align-self: flex-start;
    align-items: flex-start;
}

.msg.me {
    align-self: flex-end;
    align-items: flex-end;
}

.author {
    margin: 0 4px 1px;
    font-size: 9px;
    font-weight: 700;
}

.bubble {
    padding: 5px 9px;
    font-size: 11px;
    line-height: 1.3;
    word-break: break-word;
    border-radius: 14px;
    background: #2a2438;
}

.msg.them .bubble {
    border-bottom-left-radius: 4px;
}

.msg.me .bubble {
    background: #7c4dff;
    border-bottom-right-radius: 4px;
}

.bubble.location {
    display: flex;
    align-items: center;
    gap: 6px;
}

.time {
    display: flex;
    align-items: center;
    gap: 2px;
    margin: 1px 4px 0;
    font-size: 8px;
    color: rgba(255, 255, 255, 0.45);
}

.composer {
    flex: none;
    display: flex;
    align-items: center;
    gap: 5px;
    padding: 5px 6px 7px;
}

.form {
    flex: 1;
    min-height: 0;
    overflow-y: auto;
    display: flex;
    flex-direction: column;
    gap: 8px;
    padding: 12px 12px;
}

.logo {
    width: 54px;
    height: 54px;
    margin: 6px auto 0;
    border-radius: 16px;
    display: flex;
    align-items: center;
    justify-content: center;
    background: linear-gradient(135deg, #7c4dff, #b03a8c);
    box-shadow: 0 4px 14px rgba(124, 77, 255, 0.4);
}

.field-label {
    display: flex;
    flex-direction: column;
    gap: 3px;
    font-size: 10px;
    font-weight: 600;
    opacity: 0.85;
}

.input {
    height: 28px;
    min-width: 0;
    padding: 0 10px;
    border-radius: 8px;
    background: #2a2438;
    color: #fff;
    font-size: 11px;
    font-weight: 400;
    outline: none;
    user-select: text;
}

.input.area {
    height: auto;
    padding: 6px 10px;
    resize: none;
}

.input::placeholder {
    color: rgba(255, 255, 255, 0.4);
    text-transform: none;
}

.input:focus {
    box-shadow: 0 0 0 1px #7c4dff;
}

.primary {
    height: 30px;
    border-radius: 999px;
    background: #7c4dff;
    font-size: 11px;
    font-weight: 700;
}

.primary.danger {
    background: #c5221f;
}

.primary:disabled {
    background: #3c3650;
    cursor: default;
}

.small-btn {
    flex: none;
    height: 22px;
    padding: 0 10px;
    border-radius: 999px;
    background: #7c4dff;
    font-size: 10px;
    font-weight: 700;
}

.small-btn:disabled {
    opacity: 0.5;
}

.send {
    width: 28px;
    height: 28px;
    flex: none;
    display: flex;
    align-items: center;
    justify-content: center;
    border-radius: 999px;
    background: #7c4dff;
}

.send:disabled {
    background: #3c3650;
    cursor: default;
}
</style>
