using Godot;
using System;
using System.Collections.Generic;
using System.Threading.Tasks;

public partial class LeaderboardService : Node
{
	// Configuration SilentWolf (à remplacer par vos vraies clés)
	private const string API_BASE_URL = "https://api.silentwolf.com";
	private const string GAME_ID = "votre_game_id";
	private const string API_KEY = "votre_api_key";
	private const string LEADERBOARD_ID = "gridmind_leaderboard";
	
	// Stockage local robuste
	private const string LOCAL_FILE = "user://leaderboard.json";
	private const int MAX_ENTRIES = 50;
	
	public enum ScoreType { Math, Word, Total }
	
	/// <summary>
	/// Soumet un score au leaderboard local (toujours disponible)
	/// </summary>
	public bool SubmitScoreLocal(string playerName, int score, ScoreType type, int difficulty = 1)
	{
		try
		{
			var data = LoadLocalData();
			string key = type.ToString().ToLower();
			
			if (!data.ContainsKey(key))
				data[key] = new Godot.Collections.Array();
			
			var entries = data[key].AsGodotArray();
			
			// Créer nouvelle entrée
			var entry = new Godot.Collections.Dictionary
			{
				["player_name"] = SanitizePlayerName(playerName),
				["score"] = score,
				["difficulty"] = difficulty,
				["timestamp"] = Time.GetUnixTimeFromSystem(),
				["date"] = Time.GetDateStringFromSystem()
			};
			
			entries.Add(entry);
			
			// Trier par score décroissant
			SortEntriesByScore(entries);
			
			// Garder seulement MAX_ENTRIES
			while (entries.Count > MAX_ENTRIES)
				entries.RemoveAt(entries.Count - 1);
			
			data[key] = entries;
			SaveLocalData(data);
			
			GD.Print($"Score local sauvegardé: {playerName} - {score} ({type})");
			return true;
		}
		catch (Exception ex)
		{
			GD.PrintErr("Erreur sauvegarde locale: " + ex.Message);
			return false;
		}
	}
	
	/// <summary>
	/// Récupère les meilleurs scores locaux
	/// </summary>
	public List<LeaderboardEntry> GetTopScoresLocal(ScoreType type, int limit = 10)
	{
		var scores = new List<LeaderboardEntry>();
		
		try
		{
			var data = LoadLocalData();
			string key = type.ToString().ToLower();
			
			if (!data.ContainsKey(key))
				return scores;
			
			var entries = data[key].AsGodotArray();
			
			for (int i = 0; i < entries.Count && i < limit; i++)
			{
				var entry = entries[i].AsGodotDictionary();
				scores.Add(new LeaderboardEntry
				{
					PlayerName = entry.GetValueOrDefault("player_name", "Anonymous").AsString(),
					Score = entry.GetValueOrDefault("score", 0).AsInt32(),
					Rank = i + 1,
					Timestamp = entry.GetValueOrDefault("date", "").AsString()
				});
			}
		}
		catch (Exception ex)
		{
			GD.PrintErr("Erreur lecture locale: " + ex.Message);
		}
		
		return scores;
	}
	
	private Godot.Collections.Dictionary LoadLocalData()
	{
		if (!FileAccess.FileExists(LOCAL_FILE))
			return new Godot.Collections.Dictionary();
		
		try
		{
			using var file = FileAccess.Open(LOCAL_FILE, FileAccess.ModeFlags.Read);
			var json = new Json();
			if (json.Parse(file.GetAsText()) == Error.Ok)
				return json.Data.AsGodotDictionary();
		}
		catch (Exception ex)
		{
			GD.PrintErr("Erreur lecture fichier: " + ex.Message);
		}
		
		return new Godot.Collections.Dictionary();
	}
	
	private void SaveLocalData(Godot.Collections.Dictionary data)
	{
		try
		{
			using var file = FileAccess.Open(LOCAL_FILE, FileAccess.ModeFlags.Write);
			file.StoreString(Json.Stringify(data));
		}
		catch (Exception ex)
		{
			GD.PrintErr("Erreur écriture fichier: " + ex.Message);
		}
	}
	
	private void SortEntriesByScore(Godot.Collections.Array entries)
	{
		// Simple bubble sort pour Godot Array
		for (int i = 0; i < entries.Count - 1; i++)
		{
			for (int j = 0; j < entries.Count - i - 1; j++)
			{
				var a = entries[j].AsGodotDictionary();
				var b = entries[j + 1].AsGodotDictionary();
				int scoreA = a["score"].AsInt32();
				int scoreB = b["score"].AsInt32();
				
				if (scoreA < scoreB)
				{
					var temp = entries[j];
					entries[j] = entries[j + 1];
					entries[j + 1] = temp;
				}
			}
		}
	}
	
	/// <summary>
	/// Efface tous les scores locaux
	/// </summary>
	public void ClearLocalScores()
	{
		if (FileAccess.FileExists(LOCAL_FILE))
		{
			DirAccess.RemoveAbsolute(LOCAL_FILE);
			GD.Print("Leaderboard local effacé");
		}
	}

	// Structure pour les données du leaderboard
	public struct LeaderboardEntry
	{
		public string PlayerName;
		public int Score;
		public int Rank;
		public string Timestamp;
	}

	// Instance singleton
	private static LeaderboardService _instance;
	public static LeaderboardService Instance
	{
		get
		{
			if (_instance == null)
				_instance = new LeaderboardService();
			return _instance;
		}
	}

	private LeaderboardService() { }

	/// <summary>
	/// Soumet un score au leaderboard
	/// </summary>
	public async Task<bool> SubmitScore(string playerName, int totalScore)
	{
		try
		{
			// Créer la requête HTTP
			var http = new HttpRequest();
			var scene = Engine.GetMainLoop() as SceneTree;
			scene.Root.AddChild(http);
			
			// Préparer les données
			var scoreData = new Godot.Collections.Dictionary
			{
				{"game_id", GAME_ID},
				{"leaderboard_id", LEADERBOARD_ID},
				{"player_name", playerName},
				{"score", totalScore}
			};

			var jsonString = Json.Stringify(scoreData);
			var headers = new string[] {
				"Content-Type: application/json",
				"x-api-key: " + API_KEY
			};

			// Envoyer la requête POST
			var error = http.Request(
				$"{API_BASE_URL}/post_score",
				headers,
				HttpClient.Method.Post,
				jsonString
			);

			if (error != Error.Ok)
			{
				GD.PrintErr("Erreur requête HTTP: ", error);
				http.QueueFree();
				return false;
			}

			// Attendre la réponse
			var tcs = new TaskCompletionSource<int>();
			http.RequestCompleted += (result, responseCode, responseHeaders, body) =>
			{
				http.QueueFree();
				tcs.SetResult((int)responseCode);
			};
			
			var responseCode = await tcs.Task;

			if (responseCode >= 200 && responseCode < 300)
			{
				GD.Print("Score soumis avec succès: ", playerName, " - ", totalScore);
				return true;
			}
			else
			{
				GD.PrintErr("Erreur soumission score: ", responseCode);
				return false;
			}
		}
		catch (Exception ex)
		{
			GD.PrintErr("Exception lors de la soumission du score: ", ex.Message);
			return false;
		}
	}

	/// <summary>
	/// Récupère le Top 10 des scores
	/// </summary>
	public async Task<List<LeaderboardEntry>> GetTop10Scores()
	{
		var scores = new List<LeaderboardEntry>();

		try
		{
			// Créer la requête HTTP
			var http = new HttpRequest();
			var scene = Engine.GetMainLoop() as SceneTree;
			scene.Root.AddChild(http);

			var headers = new string[] {
				"Content-Type: application/json",
				"x-api-key: " + API_KEY
			};

			// Envoyer la requête GET
			var error = http.Request(
				$"{API_BASE_URL}/get_leaderboard?game_id={GAME_ID}&leaderboard_id={LEADERBOARD_ID}&limit=10",
				headers,
				HttpClient.Method.Get
			);

			if (error != Error.Ok)
			{
				GD.PrintErr("Erreur requête HTTP: ", error);
				http.QueueFree();
				return scores;
			}

			// Attendre la réponse
			var tcs = new TaskCompletionSource<(int code, byte[] body)>();
			http.RequestCompleted += (result, responseCode, responseHeaders, body) =>
			{
				http.QueueFree();
				tcs.SetResult(((int)responseCode, body));
			};
			
			var response = await tcs.Task;
			http.QueueFree();
			var responseCode = response.code;
			var responseBody = System.Text.Encoding.UTF8.GetString(response.body);

			if (responseCode >= 200 && responseCode < 300)
			{
				// Parser la réponse JSON
				var json = new Json();
				var parseResult = json.Parse(responseBody);

				if (parseResult == Error.Ok)
				{
					var data = json.Data.AsGodotDictionary();
					
					if (data.ContainsKey("leaderboard"))
					{
						var leaderboard = data["leaderboard"].AsGodotArray();
						
						for (int i = 0; i < leaderboard.Count && i < 10; i++)
						{
							var entry = leaderboard[i].AsGodotDictionary();
							
							var leaderboardEntry = new LeaderboardEntry
							{
								PlayerName = entry.ContainsKey("player_name") ? entry["player_name"].AsString() : "Anonymous",
								Score = entry.ContainsKey("score") ? entry["score"].AsInt32() : 0,
								Rank = i + 1,
								Timestamp = entry.ContainsKey("timestamp") ? entry["timestamp"].AsString() : ""
							};
							
							scores.Add(leaderboardEntry);
						}
						
						GD.Print("Top 10 récupéré: ", scores.Count, " entrées");
					}
				}
				else
				{
					GD.PrintErr("Erreur parsing JSON: ", parseResult);
				}
			}
			else
			{
				GD.PrintErr("Erreur récupération leaderboard: ", responseCode);
			}
		}
		catch (Exception ex)
		{
			GD.PrintErr("Exception lors de la récupération du leaderboard: ", ex.Message);
		}

		return scores;
	}

	/// <summary>
	/// Alternative: Version Firebase (plus simple mais nécessite configuration)
	/// </summary>
	public async Task<bool> SubmitScoreFirebase(string playerName, int totalScore)
	{
		try
		{
			// URL Firebase Realtime Database (remplacer par votre URL)
			var firebaseUrl = "https://votre-projet.firebaseio.com/leaderboard.json";
			
			var http = new HttpRequest();
			var scene = Engine.GetMainLoop() as SceneTree;
			scene.Root.AddChild(http);

			var scoreData = new Godot.Collections.Dictionary
			{
				{"player_name", playerName},
				{"score", totalScore},
				{"timestamp", Time.GetUnixTimeFromSystem()}
			};

			var jsonString = Json.Stringify(scoreData);
			var headers = new string[] { "Content-Type: application/json" };

			var error = http.Request(firebaseUrl, headers, HttpClient.Method.Post, jsonString);

			if (error != Error.Ok)
			{
				GD.PrintErr("Erreur requête Firebase: ", error);
				http.QueueFree();
				return false;
			}

			var tcs = new TaskCompletionSource<long>();
			http.RequestCompleted += (result, responseCode, responseHeaders, body) =>
			{
				http.QueueFree();
				tcs.SetResult(responseCode);
			};
			
			var responseCode = (int)await tcs.Task;

			GD.Print("Score soumis à Firebase: ", playerName, " - ", totalScore);
			return responseCode >= 200 && responseCode < 300;
		}
		catch (Exception ex)
		{
			GD.PrintErr("Exception Firebase: ", ex.Message);
			return false;
		}
	}

	/// <summary>
	/// Alternative: Récupération depuis Firebase
	/// </summary>
	public async Task<List<LeaderboardEntry>> GetTop10ScoresFirebase()
	{
		var scores = new List<LeaderboardEntry>();

		try
		{
			var firebaseUrl = "https://votre-projet.firebaseio.com/leaderboard.json?orderBy=\"score\"&limitToFirst=10";
			
			var http = new HttpRequest();
			var scene = Engine.GetMainLoop() as SceneTree;
			scene.Root.AddChild(http);

			var error = http.Request(firebaseUrl);

			if (error != Error.Ok)
			{
				GD.PrintErr("Erreur requête Firebase: ", error);
				http.QueueFree();
				return scores;
			}

			var tcs = new TaskCompletionSource<(long code, byte[] body)>();
			http.RequestCompleted += (result, responseCode, responseHeaders, body) =>
			{
				tcs.SetResult((responseCode, body));
			};
			
			var response = await tcs.Task;
			http.QueueFree();
			var responseCode = (int)response.code;
			var responseBody = System.Text.Encoding.UTF8.GetString(response.body);

			if (responseCode >= 200 && responseCode < 300)
			{
				var json = new Json();
				var parseResult = json.Parse(responseBody);

				if (parseResult == Error.Ok)
				{
					var data = json.Data.AsGodotDictionary();
					var allScores = new List<(string key, Godot.Collections.Dictionary entry)>();

					foreach (var key in data.Keys)
					{
						var entry = data[key].AsGodotDictionary();
						allScores.Add((key.AsString(), entry));
					}

					// Trier par score décroissant
					allScores.Sort((a, b) => b.entry["score"].AsInt32().CompareTo(a.entry["score"].AsInt32()));

					// Prendre les 10 premiers
					for (int i = 0; i < Math.Min(10, allScores.Count); i++)
					{
						var entry = allScores[i].entry;
						
						scores.Add(new LeaderboardEntry
						{
							PlayerName = entry.ContainsKey("player_name") ? entry["player_name"].AsString() : "Anonymous",
							Score = entry.ContainsKey("score") ? entry["score"].AsInt32() : 0,
							Rank = i + 1,
							Timestamp = entry.ContainsKey("timestamp") ? entry["timestamp"].AsString() : ""
						});
					}
				}
			}
		}
		catch (Exception ex)
		{
			GD.PrintErr("Exception Firebase leaderboard: ", ex.Message);
		}

		return scores;
	}

	/// <summary>
	/// Calcule le score total (Math + Words)
	/// </summary>
	public static int CalculateTotalScore(int mathScore, int wordsScore)
	{
		return mathScore + wordsScore;
	}

	/// <summary>
	/// Formate le score pour l'affichage
	/// </summary>
	public static string FormatScore(int score)
	{
		return score.ToString("N0");
	}

	/// <summary>
	/// Valide un nom de joueur
	/// </summary>
	public static bool ValidatePlayerName(string name)
	{
		if (string.IsNullOrEmpty(name))
			return false;

		if (name.Length < 3 || name.Length > 20)
			return false;

		// Caractères autorisés: lettres, chiffres, underscores, espaces
		foreach (char c in name)
		{
			if (!char.IsLetterOrDigit(c) && c != '_' && c != ' ')
				return false;
		}

		return true;
	}

	/// <summary>
	/// Nettoie un nom de joueur
	/// </summary>
	public static string SanitizePlayerName(string name)
	{
		if (string.IsNullOrEmpty(name))
			return "Anonymous";

		// Supprimer les caractères invalides et limiter la longueur
		var sanitized = "";
		foreach (char c in name)
		{
			if (char.IsLetterOrDigit(c) || c == '_' || c == ' ')
				sanitized += c;
		}

		return sanitized.Substring(0, Math.Min(20, sanitized.Length)).Trim();
	}
}
