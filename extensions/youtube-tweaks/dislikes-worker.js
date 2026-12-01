/** @param {string} id */
async function getCount(id) {
	const response = await fetch(
		`https://returnyoutubedislikeapi.com/votes?videoId=${id}`,
		{
			credentials: "omit",
			referrerPolicy: "no-referrer",
			redirect: "error",
			priority: "low",
			signal: AbortSignal.timeout(5000),
		},
	);
	if (!response.ok) return null;
	const data = await response.json();
	return !data?.deleted && Number.isSafeInteger(data?.dislikes) && data.dislikes >= 0
		? data.dislikes
		: null;
}

chrome.runtime.onMessage.addListener((message, sender, reply) => {
	if (sender.origin !== "https://www.youtube.com" || sender.frameId !== 0) return;
	if (
		message?.type !== "dislike-count" ||
		typeof message.id !== "string" ||
		!/^[\w-]{11}$/.test(message.id)
	)
		return;

	getCount(message.id).then(reply, () => reply(null));
	return true;
});
