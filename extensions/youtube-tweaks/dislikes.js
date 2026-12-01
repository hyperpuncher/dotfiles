(() => {
	const buttonSelector =
		"ytd-watch-metadata :is(#segmented-dislike-button, dislike-button-view-model) button";
	/** @type {{ id: string, controller: AbortController } | null} */
	let current = null;

	function videoId() {
		return location.pathname === "/watch"
			? new URLSearchParams(location.search).get("v")
			: null;
	}

	/**
	 * @param {string} id
	 * @param {number} count
	 * @param {AbortSignal} signal
	 */
	function showCount(id, count, signal) {
		const mount = () => {
			if (signal.aborted || videoId() !== id) return true;
			const watchId = document
				.querySelector("ytd-watch-flexy")
				?.getAttribute("video-id");
			if (watchId && watchId !== id) return false;
			const button = document.querySelector(buttonSelector);
			if (!button) return false;
			const label = button.querySelector(
				".ytSpecButtonShapeNextButtonTextContent, .yt-spec-button-shape-next__button-text-content",
			);
			if (label?.textContent.trim()) return true;

			const description = `${count.toLocaleString()} estimated dislikes`;
			const badge = document.createElement("span");
			badge.textContent = count.toLocaleString(undefined, { notation: "compact" });
			badge.title = description;
			// Icon-only variants need a text slot and YouTube's icon-plus-text layout.
			const dashed = button.classList.contains(
				"yt-spec-button-shape-next--icon-button",
			);
			const icon = dashed
				? "yt-spec-button-shape-next--icon-button"
				: "ytSpecButtonShapeNextIconButton";
			const leading = dashed
				? "yt-spec-button-shape-next--icon-leading"
				: "ytSpecButtonShapeNextIconLeading";
			const resized = button.classList.replace(icon, leading);
			if (!label)
				badge.className = dashed
					? "yt-spec-button-shape-next__button-text-content"
					: "ytSpecButtonShapeNextButtonTextContent";
			const describe =
				!button.hasAttribute("aria-description") &&
				!button.hasAttribute("aria-describedby");
			if (describe) button.setAttribute("aria-description", description);
			(label || button).append(badge);
			signal.addEventListener(
				"abort",
				() => {
					badge.remove();
					if (resized) button.classList.replace(leading, icon);
					if (
						describe &&
						button.getAttribute("aria-description") === description
					) {
						button.removeAttribute("aria-description");
					}
				},
				{ once: true },
			);
			return true;
		};

		if (mount()) return;
		const observer = new MutationObserver(() => {
			if (mount()) observer.disconnect();
		});
		observer.observe(document.body, {
			childList: true,
			subtree: true,
			attributes: true,
			attributeFilter: ["video-id"],
		});
		AbortSignal.any([signal, AbortSignal.timeout(8000)]).addEventListener(
			"abort",
			() => observer.disconnect(),
			{ once: true },
		);
	}

	async function update() {
		const id = videoId();
		if (id === current?.id) return;
		current?.controller.abort();
		current = null;
		if (!id || !/^[\w-]{11}$/.test(id)) return;

		const controller = new AbortController();
		current = { id, controller };
		const { signal } = controller;
		let count;
		try {
			count = await chrome.runtime.sendMessage({ type: "dislike-count", id });
		} catch {
			return; // Reloading the extension can invalidate the script in an open tab.
		}
		if (Number.isSafeInteger(count) && count >= 0) showCount(id, count, signal);
	}

	document.addEventListener("yt-navigate-finish", update);
	update();
})();
