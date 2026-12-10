export interface Wallpaper {
    id: string;
    name: string;
    css: string;
}

export const wallpapers: Wallpaper[] = [
    {
        id: "aurora",
        name: "Aurora",
        css: "radial-gradient(120% 80% at 20% 0%, #4b5fd6 0%, transparent 60%), radial-gradient(120% 90% at 100% 100%, #b03a8c 0%, transparent 55%), #141629",
    },
    {
        id: "ember",
        name: "Ember",
        css: "radial-gradient(120% 80% at 85% 0%, #e8710a 0%, transparent 58%), radial-gradient(120% 90% at 0% 100%, #b3261e 0%, transparent 55%), #1c1110",
    },
    {
        id: "ocean",
        name: "Ocean",
        css: "radial-gradient(120% 80% at 0% 0%, #0f9d8a 0%, transparent 58%), radial-gradient(120% 90% at 100% 100%, #1a5fd0 0%, transparent 58%), #0a1824",
    },
    {
        id: "forest",
        name: "Forest",
        css: "radial-gradient(130% 80% at 50% 0%, #2e7d32 0%, transparent 60%), radial-gradient(120% 80% at 100% 100%, #7c8a1c 0%, transparent 55%), #0e1a12",
    },
    {
        id: "mono",
        name: "Mono",
        css: "radial-gradient(120% 80% at 25% 0%, #4a4d55 0%, transparent 60%), radial-gradient(120% 90% at 100% 100%, #26282e 0%, transparent 55%), #0f1012",
    },
    {
        id: "dusk",
        name: "Dusk",
        css: "radial-gradient(140% 70% at 50% 110%, #f28b30 0%, transparent 55%), linear-gradient(180deg, #1d1838 0%, #5a2a6b 55%, #a8406a 100%)",
    },
];

export const defaultWallpaper = "aurora";

export function toWallpaperId(id: unknown): string {
    return typeof id === "string" && wallpapers.some((entry) => entry.id === id) ? id : defaultWallpaper;
}

export function wallpaperCss(id: unknown): string {
    const found = wallpapers.find((entry) => entry.id === toWallpaperId(id));
    return (found ?? wallpapers[0]).css;
}
