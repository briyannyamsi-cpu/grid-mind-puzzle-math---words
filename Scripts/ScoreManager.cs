using Godot;
using System;

public partial class ScoreManager : Node
{
	// Propriétés statiques pour être accessibles partout
	public int MathScore { get; private set; } = 0;
	public int WordScore { get; private set; } = 0;

	public int TotalScore => MathScore + WordScore;

	// Sauvegarde locale simple
	private const string SavePath = "user://gridmind_score.save";

	public override void _Ready()
	{
		LoadScore();
	}

	public void AddMathPoints(int points)
	{
		MathScore += points;
		if (MathScore < 0) MathScore = 0; // Pas de score négatif
		SaveScore();
	}

	public void AddWordPoints(int points)
	{
		WordScore += points;
		if (WordScore < 0) WordScore = 0;
		SaveScore();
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
