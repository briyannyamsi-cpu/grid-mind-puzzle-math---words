using Godot;
using System;
using System.Collections.Generic;
using System.IO;
using System.Text.Json;

/// <summary>
/// Référentiel de mots chargé de manière asynchrone depuis un JSON.
/// Structure prévue pour grossir vers 10k+ entrées.
/// </summary>
public partial class WordRepository : Node
{
	[Signal] public delegate void RepositoryLoadedEventHandler(bool success, int totalWords, int categories);

	private readonly Dictionary<string, List<string>> _wordsByCategory = new();
	private readonly Dictionary<string, string> _chunkPathByCategory = new();
	private readonly HashSet<string> _loadedCategories = new();
	private readonly Random _rng = new();

	private bool _isLoaded = false;
	private bool _isLoading = false;
	private int _totalWords = 0;

	public bool IsLoadedData() => _isLoaded;
	public bool IsLoadingData() => _isLoading;
	public int GetTotalWords() => _totalWords;

	public override void _Ready()
	{
		StartLoadAsync();
	}

	public void StartLoadAsync(string repoPath = "res://Data/words/index.json")
	{
		if (_isLoading || _isLoaded)
			return;

		_isLoading = true;
		var absolutePath = ProjectSettings.GlobalizePath(repoPath);

		System.Threading.Tasks.Task.Run(() =>
		{
			bool ok = false;
			int total = 0;
			int catCount = 0;
			Dictionary<string, List<string>> loaded = new();
			Dictionary<string, string> chunkPaths = new();
			HashSet<string> loadedCats = new();

			try
			{
				if (File.Exists(absolutePath) && absolutePath.EndsWith("index.json", StringComparison.OrdinalIgnoreCase))
				{
					LoadFromIndex(absolutePath, loaded, chunkPaths, loadedCats, ref total, ref catCount);
					ok = catCount > 0;
				}
				else if (File.Exists(absolutePath))
				{
					// Compat ancien format monolithique
					var json = File.ReadAllText(absolutePath);
					using var doc = JsonDocument.Parse(json);
					if (doc.RootElement.TryGetProperty("categories", out var cats) && cats.ValueKind == JsonValueKind.Object)
					{
						foreach (var cat in cats.EnumerateObject())
						{
							var words = ParseWordsArray(cat.Value);
							if (words.Count > 0)
							{
								var key = cat.Name.ToUpperInvariant();
								loaded[key] = words;
								loadedCats.Add(key);
								total += words.Count;
							}
						}
					}
					catCount = loaded.Count;
					ok = catCount > 0 && total > 0;
				}
			}
			catch (Exception e)
			{
				GD.PrintErr($"WordRepository load error: {e.Message}");
			}

			Callable.From(() => FinishLoad(ok, total, catCount, loaded, chunkPaths, loadedCats)).CallDeferred();
		});
	}

	private void FinishLoad(bool success, int totalWords, int categories, Dictionary<string, List<string>> loaded, Dictionary<string, string> chunkPaths, HashSet<string> loadedCats)
	{
		_isLoading = false;
		_isLoaded = success;

		_wordsByCategory.Clear();
		_chunkPathByCategory.Clear();
		_loadedCategories.Clear();
		if (success)
		{
			foreach (var kv in loaded)
				_wordsByCategory[kv.Key] = kv.Value;
			foreach (var kv in chunkPaths)
				_chunkPathByCategory[kv.Key] = kv.Value;
			foreach (var c in loadedCats)
				_loadedCategories.Add(c);
			_totalWords = totalWords;
		}
		else
		{
			_totalWords = 0;
		}

		EmitSignal(SignalName.RepositoryLoaded, success, _totalWords, categories);
	}

	public string GetRandomCategory()
	{
		if (!_isLoaded)
			return "";

		var keys = new List<string>();
		keys.AddRange(_wordsByCategory.Keys);
		foreach (var k in _chunkPathByCategory.Keys)
		{
			if (!keys.Contains(k))
				keys.Add(k);
		}
		if (keys.Count == 0)
			return "";
		return keys[_rng.Next(keys.Count)];
	}

	public string[] GetRandomWords(string category, int count = 8, int minLength = 3, int maxLength = 12)
	{
		var outWords = new List<string>();
		if (!_isLoaded || (_wordsByCategory.Count == 0 && _chunkPathByCategory.Count == 0) || count <= 0)
			return Array.Empty<string>();

		var cat = (category ?? "").Trim().ToUpperInvariant();
		if (cat == "" || (!_wordsByCategory.ContainsKey(cat) && !_chunkPathByCategory.ContainsKey(cat)))
			cat = GetRandomCategory();
		if (cat == "")
			return Array.Empty<string>();

		EnsureCategoryLoaded(cat);
		if (!_wordsByCategory.ContainsKey(cat))
			return Array.Empty<string>();

		var pool = _wordsByCategory[cat];
		var filtered = new List<string>();
		foreach (var w in pool)
		{
			if (w.Length >= minLength && w.Length <= maxLength)
				filtered.Add(w);
		}

		if (filtered.Count == 0)
			return Array.Empty<string>();

		Shuffle(filtered);
		var take = Math.Min(count, filtered.Count);
		for (int i = 0; i < take; i++)
			outWords.Add(filtered[i]);

		return outWords.ToArray();
	}

	private void EnsureCategoryLoaded(string category)
	{
		if (_loadedCategories.Contains(category))
			return;
		if (!_chunkPathByCategory.TryGetValue(category, out var chunkPath))
			return;

		try
		{
			var abs = ProjectSettings.GlobalizePath(chunkPath);
			if (!File.Exists(abs))
				return;

			var json = File.ReadAllText(abs);
			using var doc = JsonDocument.Parse(json);
			if (!doc.RootElement.TryGetProperty("words", out var wordsEl) || wordsEl.ValueKind != JsonValueKind.Array)
				return;

			var parsed = ParseWordsArray(wordsEl);
			if (parsed.Count > 0)
				_wordsByCategory[category] = parsed;
			_loadedCategories.Add(category);
		}
		catch (Exception e)
		{
			GD.PrintErr($"WordRepository category load error ({category}): {e.Message}");
		}
	}

	private void LoadFromIndex(string indexAbsolutePath, Dictionary<string, List<string>> loaded, Dictionary<string, string> chunkPaths, HashSet<string> loadedCats, ref int total, ref int catCount)
	{
		var json = File.ReadAllText(indexAbsolutePath);
		using var doc = JsonDocument.Parse(json);
		if (!doc.RootElement.TryGetProperty("categories", out var cats) || cats.ValueKind != JsonValueKind.Object)
			return;

		var indexDir = Path.GetDirectoryName(indexAbsolutePath) ?? "";
		foreach (var cat in cats.EnumerateObject())
		{
			var key = cat.Name.ToUpperInvariant();
			if (cat.Value.TryGetProperty("chunk", out var chunkEl) && chunkEl.ValueKind == JsonValueKind.String)
			{
				var rel = chunkEl.GetString() ?? "";
				var normalizedRel = rel.Replace("\\", "/");
				var joined = Path.Combine(indexDir, normalizedRel);
				var resPath = "res://" + Path.GetRelativePath(ProjectSettings.GlobalizePath("res://"), joined).Replace("\\", "/");
				chunkPaths[key] = resPath;
			}

			if (cat.Value.TryGetProperty("preload", out var preloadEl) && preloadEl.ValueKind == JsonValueKind.Array)
			{
				var words = ParseWordsArray(preloadEl);
				if (words.Count > 0)
				{
					loaded[key] = words;
					loadedCats.Add(key);
					total += words.Count;
				}
			}

			if (cat.Value.TryGetProperty("count", out var countEl) && countEl.ValueKind == JsonValueKind.Number && countEl.TryGetInt32(out var c))
			{
				if (!loaded.ContainsKey(key))
					total += Math.Max(0, c);
			}
		}

		var unique = new HashSet<string>(chunkPaths.Keys);
		foreach (var c in loaded.Keys) unique.Add(c);
		catCount = unique.Count;
	}

	private List<string> ParseWordsArray(JsonElement wordsEl)
	{
		var words = new List<string>();
		if (wordsEl.ValueKind != JsonValueKind.Array)
			return words;

		foreach (var w in wordsEl.EnumerateArray())
		{
			if (w.ValueKind != JsonValueKind.String) continue;
			var clean = (w.GetString() ?? "").Trim().ToUpperInvariant();
			if (clean.Length >= 2)
				words.Add(clean);
		}
		return words;
	}

	private void Shuffle(List<string> list)
	{
		for (int i = list.Count - 1; i > 0; i--)
		{
			int j = _rng.Next(i + 1);
			(list[i], list[j]) = (list[j], list[i]);
		}
	}
}
