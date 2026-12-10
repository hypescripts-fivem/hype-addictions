<template>
    <div class="flex min-h-0 flex-1 flex-col">
        <div class="tabs">
            <button type="button" :class="{ active: tab === 'phone' }" @click="tab = 'phone'"><Smartphone class="size-3.5" /> Phone</button>
            <button type="button" :class="{ active: tab === 'profile' }" @click="openProfile"><UserRound class="size-3.5" /> Profile</button>
            <button type="button" :class="{ active: tab === 'security' }" @click="openSecurity"><LockKeyhole class="size-3.5" /> Security</button>
        </div>

        <div v-if="tab === 'phone'" class="flex flex-1 flex-col gap-2 p-3">
            <div class="row">
                <span class="badge bg-[#5f6368]"><Hash class="size-3.5" /></span>
                <span class="flex-1">
                    <span class="block text-[10px] opacity-60">Serial number</span>
                    <span class="block font-mono text-[12px] font-semibold tracking-wider">{{ phone.serial ?? "—" }}</span>
                </span>
            </div>

            <div class="row">
                <span class="badge bg-[#1a73e8]"><Phone class="size-3.5" /></span>
                <span class="min-w-0 flex-1">
                    <span class="flex items-center gap-1.5 text-[10px]">
                        <span class="opacity-60">My number</span>
                        <span v-if="phone.sim && phone.simLevel" class="sim-level" :class="phone.simLevel">{{ simLevelLabel[phone.simLevel] }}</span>
                    </span>
                    <span class="block whitespace-nowrap text-[12px] font-semibold">{{ phone.sim ?? "No SIM card" }}</span>
                </span>
                <button v-if="phone.sim" type="button" class="action" :disabled="busy" @click="eject('sim')">Remove</button>
            </div>

            <div class="row">
                <span class="badge bg-[#188038]"><BatteryCharging class="size-3.5" /></span>
                <span class="flex-1">
                    <span class="block text-[10px] opacity-60">Battery</span>
                    <span class="block text-[12px] font-semibold">{{ Math.round(phone.battery) }}%</span>
                </span>
                <button type="button" class="action danger" :disabled="busy" @click="eject('battery')">Remove</button>
            </div>

            <div class="bar"><div class="fill" :style="{ width: `${Math.round(phone.battery)}%` }" /></div>

            <p v-if="error" class="text-center text-[10px] text-[#f28b82]">{{ error }}</p>
            <p class="mt-auto text-center text-[9px] opacity-50">
                Messages are stored on this phone: whoever has it can read them. A new SIM card is a new number to the dealers.
                The more a SIM card is used, the easier the police pick it up without a VPN.
            </p>
        </div>

        <div v-else-if="tab === 'security' && pinFlow" class="flex min-h-0 flex-1 flex-col items-center px-3 pb-2 pt-3 text-center">
            <p class="w-full truncate text-[13px] font-semibold">{{ pinTitle }}</p>
            <p class="mt-0.5 w-full truncate text-[10px] opacity-60">{{ pinHint }}</p>
            <p class="pin-error">{{ pinError }}</p>
            <PinPad ref="pad" :key="pinFlow.stage" class="mt-auto" :key-size="38" :busy="busy" @complete="enterPin" />
            <button type="button" class="link mt-1.5" :disabled="busy" @click="closePinFlow">Cancel</button>
        </div>

        <div v-else-if="tab === 'security'" class="flex min-h-0 flex-1 flex-col gap-1.5 overflow-y-auto px-3 py-2.5 [scrollbar-width:none] *:flex-none">
            <p class="flex items-center justify-between gap-2">
                <span class="section">Screen lock</span>
                <span v-if="pinNote" class="flex min-w-0 items-center gap-1 truncate text-[9px] font-semibold text-[#81c995]"><Check class="size-2.5 flex-none" /> {{ pinNote }}</span>
            </p>
            <div class="row">
                <span class="badge" :class="phone.hasPin ? 'bg-[#188038]' : 'bg-[#5f6368]'"><LockKeyhole class="size-3.5" /></span>
                <span class="min-w-0 flex-1">
                    <span class="block text-[10px] opacity-60">PIN</span>
                    <span class="block truncate text-[12px] font-semibold">{{ phone.hasPin ? "On" : "Off" }}</span>
                </span>
                <template v-if="phone.hasPin">
                    <button type="button" class="action" @click="openPinFlow('change')">Change</button>
                    <button type="button" class="action danger" @click="openPinFlow('remove')">Remove</button>
                </template>
                <button v-else type="button" class="action" @click="openPinFlow('set')">Set PIN</button>
            </div>
            <p v-if="wallpaperError" class="truncate text-center text-[10px] text-[#f28b82]">{{ wallpaperError }}</p>

            <p class="section mt-1">Wallpaper</p>
            <div class="grid grid-cols-3 gap-1.5">
                <button
                    v-for="entry in wallpapers"
                    :key="entry.id"
                    type="button"
                    class="paper"
                    :aria-label="entry.name"
                    @click="pickWallpaper(entry.id)"
                >
                    <span :class="['paper-thumb', { picked: phone.wallpaper === entry.id }]" :style="{ background: entry.css }">
                        <span v-if="phone.wallpaper === entry.id" class="paper-check"><Check class="size-2.5" /></span>
                    </span>
                    <span class="paper-name">{{ entry.name }}</span>
                </button>
            </div>

            <p class="section mt-1">Reset</p>
            <button type="button" class="reset-btn" @click="confirmReset = true"><RotateCcw class="size-3.5" /> Reset phone</button>
            <p class="text-center text-[9px] leading-snug opacity-50">Erases contacts, messages, profile and HSChat. The SIM card stays.</p>
        </div>

        <form v-else class="flex flex-1 flex-col gap-3 p-3" @submit.prevent="saveProfile">
            <div class="flex flex-col items-center gap-2 pt-2">
                <span class="avatar" :style="{ background: color ?? '#5f6368' }">{{ (name || "?").charAt(0).toUpperCase() }}</span>
                <span class="text-[10px] opacity-60">Who dealers think you are</span>
            </div>

            <label class="flex flex-col gap-1">
                <span class="text-[10px] opacity-60">Name</span>
                <input
                    v-model="name"
                    class="field"
                    maxlength="24"
                    placeholder="Anonymous"
                    @focus="phone.setTyping(true)"
                    @blur="phone.setTyping(false)"
                />
            </label>

            <div class="flex flex-col gap-1">
                <span class="text-[10px] opacity-60">Colour</span>
                <div class="flex flex-wrap gap-2">
                    <button
                        v-for="option in profileColors"
                        :key="option"
                        type="button"
                        :class="['swatch', { picked: option === color }]"
                        :style="{ background: option }"
                        :aria-label="option"
                        @click="color = option"
                    />
                </div>
            </div>

            <p v-if="error" class="text-center text-[10px] text-[#f28b82]">{{ error }}</p>
            <p v-else-if="saved" class="text-center text-[10px] text-[#81c995]">Saved</p>

            <button type="submit" class="save" :disabled="busy">Save profile</button>
        </form>

        <ResetSheet v-if="confirmReset" @cancel="confirmReset = false" />
    </div>
</template>

<script setup lang="ts">
import { computed, nextTick, onBeforeUnmount, ref } from "vue";
import { BatteryCharging, Check, Hash, LockKeyhole, Phone, RotateCcw, Smartphone, UserRound } from "@lucide/vue";
import PinPad from "@/components/phone/PinPad.vue";
import ResetSheet from "@/components/phone/ResetSheet.vue";
import { wallpapers } from "@/components/phone/wallpapers";
import { profileColors, usePhoneStore, type SimLevel } from "@/stores/phone";

const phone = usePhoneStore();
const tab = ref<"phone" | "profile" | "security">("phone");
const busy = ref(false);
const error = ref<string | null>(null);
const saved = ref(false);

const name = ref("");
const color = ref<string | null>(null);

function openProfile() {
    tab.value = "profile";
    name.value = phone.profile.name ?? "";
    color.value = phone.profile.color;
    error.value = null;
    saved.value = false;
}

async function saveProfile() {
    busy.value = true;
    error.value = await phone.saveProfile({ name: name.value.trim() || null, color: color.value });
    saved.value = !error.value;
    busy.value = false;
}

const simLevelLabel: Record<SimLevel, string> = { fresh: "Fresh", used: "Used", burned: "Burned" };

const confirmReset = ref(false);
const pinNote = ref("");
let pinNoteTimer: ReturnType<typeof setTimeout> | undefined;
const wallpaperError = ref("");

function showPinNote(text: string) {
    pinNote.value = text;
    clearTimeout(pinNoteTimer);
    pinNoteTimer = setTimeout(() => { pinNote.value = ""; }, 3000);
}

onBeforeUnmount(() => clearTimeout(pinNoteTimer));

function openSecurity() {
    tab.value = "security";
    pinFlow.value = undefined;
    pinNote.value = "";
    wallpaperError.value = "";
}

type PinMode = "set" | "change" | "remove";
type PinStage = "current" | "new" | "confirm";
const pinFlow = ref<{ mode: PinMode; stage: PinStage; current: string | null; next: string }>();
const pad = ref<InstanceType<typeof PinPad> | null>(null);
const pinError = ref("");

const pinTitle = computed(() => {
    const flow = pinFlow.value;
    if (!flow) return "";
    if (flow.stage === "current") return "Enter current PIN";
    if (flow.stage === "confirm") return "Confirm new PIN";
    return flow.mode === "set" ? "Set a PIN" : "Enter new PIN";
});

const pinHint = computed(() => {
    const flow = pinFlow.value;
    if (!flow) return "";
    if (flow.stage === "current") return flow.mode === "remove" ? "To turn the screen lock off" : "To change the screen lock";
    if (flow.stage === "confirm") return "Enter the same 4 digits again";
    return "4 digits, asked when the phone opens";
});

function openPinFlow(mode: PinMode) {
    pinFlow.value = { mode, stage: mode === "set" ? "new" : "current", current: null, next: "" };
    pinError.value = "";
    pinNote.value = "";
}

function closePinFlow() {
    pinFlow.value = undefined;
    pinError.value = "";
}

async function enterPin(value: string) {
    const flow = pinFlow.value;
    if (!flow || busy.value) return;

    if (flow.stage === "current") {
        flow.current = value;
        pinError.value = "";
        if (flow.mode === "remove") return void save(flow, null);
        flow.stage = "new";
        return;
    }
    if (flow.stage === "new") {
        flow.next = value;
        pinError.value = "";
        flow.stage = "confirm";
        return;
    }
    if (value !== flow.next) {
        pinError.value = "PINs don't match. Try again.";
        pad.value?.fail();
        return;
    }
    await save(flow, value);
}

async function save(flow: NonNullable<typeof pinFlow.value>, next: string | null) {
    busy.value = true;
    const failed = await phone.changePin(flow.current, next);
    busy.value = false;
    if (pinFlow.value !== flow) return;
    if (failed) {
        pinError.value = failed;
        flow.stage = flow.mode === "set" ? "new" : "current";
        flow.current = null;
        flow.next = "";
        nextTick(() => pad.value?.fail());
        return;
    }
    closePinFlow();
    showPinNote(next === null ? "Screen lock removed" : flow.mode === "set" ? "PIN set" : "PIN changed");
}

async function pickWallpaper(id: string) {
    if (id === phone.wallpaper) return;
    wallpaperError.value = (await phone.setWallpaper(id)) ?? "";
}

function back() {
    if (confirmReset.value) {
        confirmReset.value = false;
        return true;
    }
    if (pinFlow.value) {
        closePinFlow();
        return true;
    }
    return false;
}

defineExpose({ back });

async function eject(part: "sim" | "battery") {
    busy.value = true;
    error.value = await phone.eject(part);
    busy.value = false;
}
</script>

<style scoped>
.tabs {
    display: flex;
    flex: none;
    background: #1e1e1e;
}

.tabs button {
    flex: 1;
    display: flex;
    align-items: center;
    justify-content: center;
    gap: 4px;
    height: 30px;
    font-size: 11px;
    opacity: 0.6;
    border-bottom: 2px solid transparent;
}

.tabs button.active {
    opacity: 1;
    border-bottom-color: #8ab4f8;
    color: #8ab4f8;
}

.row {
    display: flex;
    align-items: center;
    gap: 8px;
    padding: 8px 10px;
    border-radius: 12px;
    background: rgba(255, 255, 255, 0.05);
}

.badge {
    width: 26px;
    height: 26px;
    flex: none;
    display: flex;
    align-items: center;
    justify-content: center;
    border-radius: 999px;
}

.sim-level {
    padding: 0 5px;
    border-radius: 999px;
    font-size: 8px;
    font-weight: 600;
    line-height: 13px;
}

.sim-level.fresh {
    background: rgba(52, 168, 83, 0.2);
    color: #81c995;
}

.sim-level.used {
    background: rgba(251, 188, 4, 0.2);
    color: #fdd663;
}

.sim-level.burned {
    background: rgba(234, 67, 53, 0.2);
    color: #f28b82;
}

.action {
    flex: none;
    padding: 3px 9px;
    border-radius: 999px;
    background: rgba(138, 180, 248, 0.14);
    color: #8ab4f8;
    font-size: 10px;
    font-weight: 600;
    white-space: nowrap;
}

.action:hover:not(:disabled) {
    background: rgba(138, 180, 248, 0.24);
}

.action.danger {
    background: rgba(242, 139, 130, 0.14);
    color: #f28b82;
}

.action.danger:hover:not(:disabled) {
    background: rgba(242, 139, 130, 0.24);
}

.action:disabled {
    opacity: 0.5;
}

.section {
    padding-left: 2px;
    font-size: 9px;
    letter-spacing: 0.06em;
    text-transform: uppercase;
    opacity: 0.5;
}

.paper {
    display: flex;
    flex-direction: column;
    align-items: center;
    gap: 2px;
}

.paper-thumb {
    position: relative;
    width: 100%;
    height: 40px;
    border-radius: 9px;
    box-shadow: inset 0 0 0 1px rgba(255, 255, 255, 0.08);
}

.paper-thumb.picked {
    box-shadow: 0 0 0 2px #121212, 0 0 0 3.5px #8ab4f8;
}

.paper-check {
    position: absolute;
    right: 3px;
    bottom: 3px;
    width: 14px;
    height: 14px;
    display: flex;
    align-items: center;
    justify-content: center;
    border-radius: 999px;
    background: #8ab4f8;
    color: #0b1d3a;
}

.paper-name {
    font-size: 9px;
    white-space: nowrap;
    opacity: 0.7;
}

.reset-btn {
    height: 30px;
    flex: none;
    display: flex;
    align-items: center;
    justify-content: center;
    gap: 5px;
    border-radius: 999px;
    background: rgba(242, 139, 130, 0.14);
    color: #f28b82;
    font-size: 11px;
    font-weight: 600;
    white-space: nowrap;
}

.reset-btn:hover {
    background: rgba(242, 139, 130, 0.24);
}

.pin-error {
    flex: none;
    min-height: 14px;
    margin-top: 4px;
    width: 100%;
    overflow: hidden;
    color: #f28b82;
    font-size: 10px;
    line-height: 14px;
    text-overflow: ellipsis;
    white-space: nowrap;
}

.link {
    padding: 4px 10px;
    border-radius: 999px;
    color: #8ab4f8;
    font-size: 10px;
    font-weight: 600;
    white-space: nowrap;
}

.link:hover:not(:disabled) {
    background: rgba(138, 180, 248, 0.12);
}

.bar {
    height: 6px;
    border-radius: 999px;
    background: rgba(255, 255, 255, 0.1);
    overflow: hidden;
}

.fill {
    height: 100%;
    background: #34a853;
}

.avatar {
    width: 56px;
    height: 56px;
    border-radius: 999px;
    display: flex;
    align-items: center;
    justify-content: center;
    font-size: 24px;
    font-weight: 700;
}

.field {
    height: 30px;
    padding: 0 10px;
    border-radius: 10px;
    background: #2d2f33;
    color: #fff;
    font-size: 12px;
    outline: none;
    user-select: text;
}

.swatch {
    width: 22px;
    height: 22px;
    border-radius: 999px;
    box-shadow: inset 0 0 0 2px rgba(0, 0, 0, 0.25);
}

.swatch.picked {
    box-shadow: 0 0 0 2px #121212, 0 0 0 4px #fff;
}

.save {
    margin-top: auto;
    height: 30px;
    border-radius: 999px;
    background: #1a73e8;
    font-size: 11px;
    font-weight: 600;
}
</style>
