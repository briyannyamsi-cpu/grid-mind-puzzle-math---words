using Godot;
using System;

public partial class ScoreManager : Node
{
	// Propriétés statiques pour être accessibles partout
	public int MathScore { get; private set; } = 0;
	public int WordScore { get; private set; } = 0;

	public int TotalScore => MathScore + WordScore;

	/// <summary>Interop GDScript : appeler via <c>call("GetMathScore")</c> (snake_case auto non fiable selon versions).</summary>
	public int GetMathScore()
	{
		return MathScore;
	}

	public int GetWordScore()
	{
		return WordScore;
	}

	public int GetTotalScore()
	{
		return MathScore + WordScore;
	}

	// Sauvegarde locale simple
	private const string SavePath = "user://gridmind_score.save";

	public override void _Ready()
	{
		LoadScore();
	}

	public void AddMathPoints(int points)
	{
		MathScore += points;
		if (MathScore < 0) MathScore = 0;
		SaveScore();
	}

	public void AddWordPoints(int points)
	{
		WordScore += points;
		if (WordScore < 0) WordScore = 0;
		SaveScore();
	}
	
	/// <summary>Soumet les scores actuels au leaderboard local</summary>
	public void SubmitToLeaderboard(string playerName)
	{
		if (string.IsNullOrEmpty(playerName))
			playerName = "Anonymous";
		
		var leaderboard = GetNode<LeaderboardService>("/root/LeaderboardService");
		if (leaderboard != null)
		{
			// Soumettre Math
			leaderboard.Call("SubmitScoreLocal", playerName, MathScore, 0);
			// Soumettre Word
			leaderboard.Call("SubmitScoreLocal", playerName, WordScore, 1);
			// Soumettre Total
			leaderboard.Call("SubmitScoreLocal", playerName, MathScore + WordScore, 2);
			GD.Print($"Scores soumis au leaderboard: {playerName} - Math: {MathScore}, Word: {WordScore}");
		}
	}
	
	/// <summary>Réinitialise les scores pour une nouvelle session</summary>
	public void ResetSessionScores()
	{
		// Les scores cumulés restent, mais on pourrait vouloir
		// sauvegarder une "session" séparée si nécessaire
		GD.Print("Session scores prêts pour nouvelle partie");
	}

	private void SaveScore()
	{
		using var file = FileAccess.Open(SavePath, FileAccess.ModeFlags.Write);
		file.Store32((uint)MathScore);
		file.Store32((uint)WordScore);
	}

	private void LoadScore()
	{
		if (!FileAccess.FileExists(SavePath)) return;

		using var file = FileAccess.Open(SavePath, FileAccess.ModeFlags.Read);
		MathScore = (int)file.Get32();
		WordScore = (int)file.Get32();
	}
}
