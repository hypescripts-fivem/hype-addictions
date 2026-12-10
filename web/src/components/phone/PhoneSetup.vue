<template>
    <div class="setup">
        <div v-if="step === 'welcome'" class="step items-center text-center">
            <div class="mt-auto flex flex-col items-center">
                <p class="brand w-full truncate">{{ phone.brand }}</p>
                <p class="mt-1 text-[11px] opacity-80">Welcome to your new phone</p>
                <p class="mt-3 max-w-[180px] text-[10px] leading-snug opacity-55">Private by design. A few quick steps and it's yours.</p>
            </div>
            <button type="button" class="primary mt-auto" @click="go('profile')">Get started <ArrowRight class="size-3.5" /></button>
        </div>

        <template v-else>
            <header v-if="step !== 'done'" class="setup-bar">
                <button type="button" class="round-btn" aria-label="Previous step" @click="back"><ChevronLeft class="size-4" /></button>
                <div class="progress">
                    <span v-for="entry in progressSteps" :key="entry" :class="['pip', { on: progressIndex >= progressSteps.indexOf(entry) }]" />
                </div>
                <button v-if="step === 'pin'" type="button" class="skip" @click="skipPin">Skip</button>
                <span v-else class="w-[26px] flex-none" />
            </header>

            <form v-if="step === 'profile'" class="step" @submit.prevent="go('pin')">
                <h2 class="title">Who are you?</h2>
                <p class="subtitle">Dealers know you by this name. Optional.</p>
                <span class="avatar mx-auto mt-4" :style="{ background: color ?? '#5f6368' }">
                    <UserRound v-if="!name.trim()" class="size-6 opacity-80" />
                    <template v-else>{{ name.trim().charAt(0).toUpperCase() }}</template>
                </span>
                <input
                    v-model="name"
                    class="field mt-4"
                    maxlength="24"
                    placeholder="Anonymous"
                    @focus="phone.setTyping(true)"
                    @blur="phone.setTyping(false)"
                />
                <p class="mt-3 text-[9px] uppercase tracking-wider opacity-55">Colour</p>
                <div class="mt-1.5 flex justify-between">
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
                <button type="submit" class="primary mt-auto">Continue</button>
            </form>

            <div v-else-if="step === 'pin'" class="step items-center text-center">
                <h2 class="title">{{ pinStage === "enter" ? "Set a screen lock" : "Confirm your PIN" }}</h2>
                <p class="subtitle">{{ pinStage === "enter" ? "4 digits. Whoever holds the phone needs it." : "Enter the same 4 digits again." }}</p>
                <p class="pin-error">{{ pinError }}</p>
                <PinPad ref="pad" :key="pinStage" class="mt-auto mb-1" @complete="enterPin" />
            </div>

            <div v-else-if="step === 'wallpaper'" class="step">
                <h2 class="title">Pick a wallpaper</h2>
                <p class="subtitle">You can change it later in Settings.</p>
                <div class="mt-3 grid grid-cols-3 gap-2">
                    <button
                        v-for="entry in wallpapers"
                        :key="entry.id"
                        type="button"
                        class="paper"
                        :aria-label="entry.name"
                        @click="phone.wallpaper = entry.id"
                    >
                        <span :class="['paper-thumb', { picked: phone.wallpaper === entry.id }]" :style="{ background: entry.css }">
                            <span v-if="phone.wallpaper === entry.id" class="paper-check"><Check class="size-3" /></span>
                        </span>
                        <span class="paper-name">{{ entry.name }}</span>
                    </button>
                </div>
                <button type="button" class="primary mt-auto" @click="go('done')">Continue</button>
            </div>

            <div v-else class="step items-center text-center">
                <div class="mt-auto flex w-full flex-col items-center">
                    <span class="done-icon"><Check class="size-7" /></span>
                    <h2 class="title mt-4">You're all set</h2>
                    <p class="subtitle">Your {{ phone.brand }} is ready to use.</p>
                    <div class="summary mt-4">
                        <p><span class="opacity-60">Name</span><span class="truncate">{{ name.trim() || "Anonymous" }}</span></p>
                        <p><span class="opacity-60">Screen lock</span><span>{{ pin ? "PIN" : "None" }}</span></p>
                        <p><span class="opacity-60">Wallpaper</span><span>{{ wallpaperName }}</span></p>
                    </div>
                </div>
                <p class="pin-error mt-auto">{{ error }}</p>
                <button type="button" class="primary" :disabled="busy" @click="finish">{{ busy ? "Setting up…" : "Start using phone" }}</button>
                <button type="button" class="link mt-1" :disabled="busy" @click="back">Back</button>
            </div>
        </template>
    </div>
</template>

<script setup lang="ts">
import { computed, ref } from "vue";
import { ArrowRight, Check, ChevronLeft, UserRound } from "@lucide/vue";
import PinPad from "@/components/phone/PinPad.vue";
import { wallpapers } from "@/components/phone/wallpapers";
import { profileColors, usePhoneStore } from "@/stores/phone";

type Step = "welcome" | "profile" | "pin" | "wallpaper" | "done";

const phone = usePhoneStore();
const step = ref<Step>("welcome");
const order: Step[] = ["welcome", "profile", "pin", "wallpaper", "done"];
const progressSteps: Step[] = ["profile", "pin", "wallpaper"];
const progressIndex = computed(() => progressSteps.indexOf(step.value));

const name = ref(phone.profile.name ?? "");
const color = ref<string | null>(phone.profile.color ?? profileColors[1]);

const pad = ref<InstanceType<typeof PinPad> | null>(null);
const pinStage = ref<"enter" | "confirm">("enter");
const firstPin = ref("");
const pin = ref<string | null>(null);
const pinError = ref("");

const wallpaperName = computed(() => wallpapers.find((entry) => entry.id === phone.wallpaper)?.name ?? wallpapers[0].name);

const busy = ref(false);
const error = ref("");

function go(next: Step) {
    if (next === "pin") {
        pinStage.value = "enter";
        firstPin.value = "";
        pin.value = null;
        pinError.value = "";
    }
    error.value = "";
    phone.setTyping(false);
    step.value = next;
}

function enterPin(value: string) {
    if (pinStage.value === "enter") {
        firstPin.value = value;
        pinError.value = "";
        pinStage.value = "confirm";
        return;
    }
    if (value !== firstPin.value) {
        pinError.value = "PINs don't match. Try again.";
        pad.value?.fail();
        return;
    }
    pin.value = value;
    step.value = "wallpaper";
}

function skipPin() {
    pin.value = null;
    pinError.value = "";
    step.value = "wallpaper";
}

async function finish() {
    if (busy.value) return;
    busy.value = true;
    error.value = "";
    const failed = await phone.completeSetup({
        name: name.value.trim() || null,
        color: color.value,
        pin: pin.value,
        wallpaper: phone.wallpaper,
    });
    busy.value = false;
    if (failed) error.value = failed;
}

function back() {
    if (busy.value) return true;
    if (step.value === "pin" && pinStage.value === "confirm") {
        pinStage.value = "enter";
        firstPin.value = "";
        pinError.value = "";
        return true;
    }
    const index = order.indexOf(step.value);
    if (index <= 0) return false;
    go(order[index - 1]);
    return true;
}

defineExpose({ back });
</script>

<style scoped>
.setup {
    flex: 1;
    min-height: 0;
    display: flex;
    flex-direction: column;
    background: linear-gradient(180deg, rgba(0, 0, 0, 0.15) 0%, rgba(0, 0, 0, 0.45) 100%);
}

.step {
    flex: 1;
    min-height: 0;
    display: flex;
    flex-direction: column;
    padding: 6px 14px 14px;
    animation: step-in 0.25s ease-out;
}

@keyframes step-in {
    from {
        opacity: 0;
        transform: translateX(10px);
    }
}

.setup-bar {
    height: 32px;
    flex: none;
    display: flex;
    align-items: center;
    justify-content: space-between;
    padding: 0 6px;
}

.round-btn {
    width: 26px;
    height: 26px;
    flex: none;
    display: flex;
    align-items: center;
    justify-content: center;
    border-radius: 999px;
    cursor: pointer;
}

.round-btn:hover {
    background: rgba(255, 255, 255, 0.1);
}

.progress {
    display: flex;
    gap: 4px;
}

.pip {
    width: 16px;
    height: 3px;
    border-radius: 2px;
    background: rgba(255, 255, 255, 0.25);
    transition: background 0.2s;
}

.pip.on {
    background: #fff;
}

.skip {
    width: 40px;
    flex: none;
    padding: 3px 0;
    border-radius: 999px;
    font-size: 10px;
    font-weight: 600;
    white-space: nowrap;
    color: #8ab4f8;
    cursor: pointer;
}

.skip:hover {
    background: rgba(138, 180, 248, 0.12);
}

.brand {
    font-size: 30px;
    font-weight: 800;
    letter-spacing: 0.32em;
    padding-left: 0.32em;
    line-height: 1;
    background: linear-gradient(90deg, #c7d0ff, #ffffff 45%, #f3b6da);
    -webkit-background-clip: text;
    background-clip: text;
    color: transparent;
}

.title {
    font-size: 15px;
    font-weight: 600;
    line-height: 1.2;
    white-space: nowrap;
    overflow: hidden;
    text-overflow: ellipsis;
}

.subtitle {
    margin-top: 3px;
    font-size: 10px;
    line-height: 1.35;
    opacity: 0.65;
}

.avatar {
    width: 56px;
    height: 56px;
    flex: none;
    border-radius: 999px;
    display: flex;
    align-items: center;
    justify-content: center;
    font-size: 24px;
    font-weight: 700;
    transition: background 0.2s;
}

.field {
    height: 30px;
    min-width: 0;
    padding: 0 12px;
    border-radius: 999px;
    background: rgba(255, 255, 255, 0.1);
    color: #fff;
    font-size: 12px;
    outline: none;
    user-select: text;
}

.field::placeholder {
    color: rgba(255, 255, 255, 0.45);
}

.swatch {
    width: 22px;
    height: 22px;
    flex: none;
    border-radius: 999px;
    box-shadow: inset 0 0 0 2px rgba(0, 0, 0, 0.25);
    cursor: pointer;
}

.swatch.picked {
    box-shadow: 0 0 0 2px #1a1b2a, 0 0 0 4px #fff;
}

.pin-error {
    flex: none;
    min-height: 14px;
    margin-top: 6px;
    width: 100%;
    overflow: hidden;
    color: #f6aea9;
    font-size: 10px;
    line-height: 14px;
    text-overflow: ellipsis;
    white-space: nowrap;
}

.primary {
    height: 32px;
    flex: none;
    display: flex;
    align-items: center;
    justify-content: center;
    gap: 5px;
    width: 100%;
    border-radius: 999px;
    background: #fff;
    color: #141629;
    font-size: 11px;
    font-weight: 700;
    white-space: nowrap;
    cursor: pointer;
    transition: transform 0.1s, opacity 0.2s;
}

.primary:active:not(:disabled) {
    transform: scale(0.98);
}

.primary:disabled {
    opacity: 0.6;
    cursor: default;
}

.link {
    padding: 4px 10px;
    border-radius: 999px;
    font-size: 10px;
    opacity: 0.7;
    white-space: nowrap;
    cursor: pointer;
}

.link:hover {
    opacity: 1;
}

.paper {
    display: flex;
    flex-direction: column;
    align-items: center;
    gap: 3px;
    cursor: pointer;
}

.paper-thumb {
    position: relative;
    width: 100%;
    height: 92px;
    border-radius: 10px;
    box-shadow: inset 0 0 0 1px rgba(255, 255, 255, 0.08);
    transition: box-shadow 0.15s;
}

.paper-thumb.picked {
    box-shadow: 0 0 0 2px #fff;
}

.paper-check {
    position: absolute;
    right: 4px;
    bottom: 4px;
    width: 16px;
    height: 16px;
    display: flex;
    align-items: center;
    justify-content: center;
    border-radius: 999px;
    background: #fff;
    color: #141629;
}

.paper-name {
    font-size: 9px;
    white-space: nowrap;
    opacity: 0.8;
}

.done-icon {
    width: 60px;
    height: 60px;
    display: flex;
    align-items: center;
    justify-content: center;
    border-radius: 999px;
    background: rgba(129, 201, 149, 0.18);
    color: #81c995;
    box-shadow: 0 0 0 8px rgba(129, 201, 149, 0.07);
    animation: pop 0.4s cubic-bezier(0.2, 0.9, 0.3, 1.4);
}

@keyframes pop {
    from { transform: scale(0.6); opacity: 0; }
}

.summary {
    width: 100%;
    display: flex;
    flex-direction: column;
    gap: 1px;
    border-radius: 12px;
    overflow: hidden;
}

.summary p {
    display: flex;
    justify-content: space-between;
    gap: 10px;
    padding: 6px 10px;
    background: rgba(255, 255, 255, 0.07);
    font-size: 10px;
    white-space: nowrap;
}

.summary p span:last-child {
    min-width: 0;
    font-weight: 600;
}
</style>
