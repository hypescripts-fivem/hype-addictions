<template>
    <div class="pin-pad" :class="{ disabled }" :style="{ '--key': `${keySize}px` }">
        <div class="dots" :class="{ shake: shaking }" @animationend="shaking = false">
            <span v-for="index in length" :key="index" :class="['dot', { filled: index <= digits.length, error: shaking }]" />
        </div>
        <div class="keys">
            <button
                v-for="key in keys"
                :key="key.digit"
                type="button"
                class="key"
                :disabled="disabled || busy"
                @click="press(key.digit)"
            >
                <span class="text-[17px] leading-none">{{ key.digit }}</span>
                <span class="h-2 text-[7px] tracking-widest opacity-50">{{ key.letters }}</span>
            </button>
            <span />
            <button type="button" class="key" :disabled="disabled || busy" @click="press('0')">
                <span class="text-[17px] leading-none">0</span>
                <span class="h-2 text-[7px] tracking-widest opacity-50">+</span>
            </button>
            <button
                type="button"
                class="key ghost"
                :class="{ gone: !digits.length }"
                :disabled="disabled || busy || !digits.length"
                aria-label="Delete digit"
                @click="erase"
            >
                <Delete class="size-4 opacity-80" />
            </button>
        </div>
    </div>
</template>

<script setup lang="ts">
import { onBeforeUnmount, onMounted, ref, watch } from "vue";
import { Delete } from "@lucide/vue";
import { playTapSound } from "@/utils/dtmf";

const props = withDefaults(defineProps<{ length?: number; disabled?: boolean; busy?: boolean; keySize?: number }>(), { length: 4, disabled: false, busy: false, keySize: 44 });
const emit = defineEmits<{ complete: [pin: string] }>();

const keys = [
    { digit: "1", letters: "" }, { digit: "2", letters: "ABC" }, { digit: "3", letters: "DEF" },
    { digit: "4", letters: "GHI" }, { digit: "5", letters: "JKL" }, { digit: "6", letters: "MNO" },
    { digit: "7", letters: "PQRS" }, { digit: "8", letters: "TUV" }, { digit: "9", letters: "WXYZ" },
];

const digits = ref("");
const shaking = ref(false);

function press(digit: string) {
    if (props.disabled || props.busy || digits.value.length >= props.length) return;
    playTapSound();
    digits.value += digit;
    if (digits.value.length === props.length) {
        const pin = digits.value;
        setTimeout(() => emit("complete", pin), 120);
    }
}

function erase() {
    if (props.disabled || props.busy) return;
    digits.value = digits.value.slice(0, -1);
}

function clear() {
    digits.value = "";
}

function fail() {
    shaking.value = false;
    requestAnimationFrame(() => { shaking.value = true; });
    setTimeout(clear, 380);
}

watch(() => props.disabled, (disabled) => { if (disabled) clear(); });

function onKeydown(event: KeyboardEvent) {
    const target = event.target as HTMLElement | null;
    if (target && (target.tagName === "INPUT" || target.tagName === "TEXTAREA")) return;
    if (/^[0-9]$/.test(event.key)) press(event.key);
    else if (event.key === "Backspace") erase();
}

onMounted(() => window.addEventListener("keydown", onKeydown));
onBeforeUnmount(() => window.removeEventListener("keydown", onKeydown));

defineExpose({ clear, fail });
</script>

<style scoped>
.pin-pad {
    --key: 44px;
    display: flex;
    flex-direction: column;
    align-items: center;
    gap: 14px;
}

.dots {
    display: flex;
    gap: 12px;
    height: 12px;
    align-items: center;
}

.dot {
    width: 10px;
    height: 10px;
    border-radius: 999px;
    box-shadow: inset 0 0 0 1.5px rgba(255, 255, 255, 0.7);
    transition: background 0.12s, box-shadow 0.12s, transform 0.12s;
}

.dot.filled {
    background: #fff;
    box-shadow: none;
    transform: scale(1.05);
}

.dot.error {
    background: #f28b82;
    box-shadow: none;
}

.dots.shake {
    animation: shake 0.38s cubic-bezier(0.36, 0.07, 0.19, 0.97);
}

@keyframes shake {
    10%, 90% { transform: translateX(-1px); }
    20%, 80% { transform: translateX(3px); }
    30%, 50%, 70% { transform: translateX(-6px); }
    40%, 60% { transform: translateX(6px); }
}

.keys {
    display: grid;
    grid-template-columns: repeat(3, var(--key));
    gap: calc(var(--key) * 0.15) 16px;
}

.key {
    width: var(--key);
    height: var(--key);
    display: flex;
    flex-direction: column;
    align-items: center;
    justify-content: center;
    gap: 1px;
    border-radius: 999px;
    background: rgba(255, 255, 255, 0.1);
    cursor: pointer;
    transition: background 0.12s, opacity 0.2s;
}

.key:hover:not(:disabled) {
    background: rgba(255, 255, 255, 0.16);
}

.key:active:not(:disabled) {
    background: rgba(255, 255, 255, 0.26);
}

.key.ghost {
    background: transparent;
}

.key.gone {
    visibility: hidden;
}

.pin-pad.disabled .key {
    opacity: 0.3;
    cursor: default;
}

.key:disabled {
    cursor: default;
}
</style>
