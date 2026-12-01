(() => {
	/** @typedef {HTMLElement & {
	 * getVideoData?: () => { video_id?: string } | null,
	 * getAvailableQualityLevels?: () => string[],
	 * setPlaybackQualityRange?: (quality: string) => void,
	 * setPlaybackQuality?: (quality: string) => void
	 * }} YouTubePlayer
	 */
	const qualities = [
		"hd2160",
		"hd1440",
		"hd1080",
		"hd720",
		"large",
		"medium",
		"small",
		"tiny",
	];
	/** @type {string | null} */
	let appliedTo = null;

	function applyQuality() {
		const videoId =
			location.pathname === "/watch" &&
			new URLSearchParams(location.search).get("v");
		if (!videoId) {
			appliedTo = null;
			return;
		}
		if (videoId === appliedTo) return;

		const player = /** @type {YouTubePlayer | null} */ (
			document.getElementById("movie_player")
		);
		if (!player || player.classList.contains("ad-showing")) return;

		// YouTube can leave the previous video in the player during navigation.
		const playingId = player.getVideoData?.()?.video_id;
		if (playingId && playingId !== videoId) return;

		const available = player.getAvailableQualityLevels?.();
		const quality =
			Array.isArray(available) &&
			qualities.find((level) => available.includes(level));
		if (!quality || typeof player.setPlaybackQualityRange !== "function") return;

		player.setPlaybackQualityRange(quality);
		player.setPlaybackQuality?.(quality);
		appliedTo = videoId;
	}

	/** @param {Event} event */
	function onVideoReady(event) {
		if (
			event.target instanceof HTMLVideoElement &&
			event.target.closest("#movie_player")
		) {
			applyQuality();
		}
	}

	document.addEventListener("yt-navigate-finish", applyQuality);
	document.addEventListener("loadedmetadata", onVideoReady, true);
	document.addEventListener("playing", onVideoReady, true);
	applyQuality();
})();
