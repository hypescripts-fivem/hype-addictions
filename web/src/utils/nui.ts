const resourceName = (): string => (window as any).GetParentResourceName?.() ?? "hype-addictions";

export const isNative = !!(window as any).invokeNative;

let debugEnabled = false;

export function setDebug(enabled: unknown) {
    debugEnabled = enabled === true;
}

export function debug(message: string, ...data: unknown[]) {
    if (!debugEnabled) return;
    console.log(`[DEBUG:WEB] ${message}`, ...data);
}

export interface NuiResponse<T = unknown> {
    success: boolean;
    error?: string;
    data?: T;
}

export async function fetchNui<T = unknown>(event: string, data?: unknown, mock?: T): Promise<NuiResponse<T>> {
    debug(`fetchNui(${event})`, data);

    if (!isNative) return { success: true, data: mock };

    try {
        const response = await fetch(`https://${resourceName()}/${event}`, {
            method: "POST",
            headers: { "Content-Type": "application/json" },
            body: JSON.stringify(data ?? {}),
        });

        const text = await response.text();
        const body = text ? JSON.parse(text) : undefined;

        if (body && typeof body === "object" && typeof body.success === "boolean") return body;
        return { success: true, data: body as T };
    } catch (error) {
        console.warn(`NUI callback "${event}" failed:`, error);
        return { success: false, error: "No response from the server." };
    }
}

type Handler = (payload: any) => void;
const handlers = new Map<string, Handler[]>();

export function onNuiMessage(action: string, handler: Handler) {
    const list = handlers.get(action) ?? [];
    list.push(handler);
    handlers.set(action, list);
}

window.addEventListener("message", (event: MessageEvent) => {
    let message = event.data;
    if (typeof message === "string") {
        try {
            message = JSON.parse(message);
        } catch {
            return;
        }
    }
    const { action, payload, data } = (message ?? {}) as { action?: string; payload?: unknown; data?: unknown };
    if (!action) return;

    for (const handler of handlers.get(action) ?? []) handler(payload ?? data);
});

export const asList = <T>(value: unknown): T[] => (Array.isArray(value) ? value : []);
