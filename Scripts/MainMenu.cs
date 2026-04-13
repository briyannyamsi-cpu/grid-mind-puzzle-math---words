using Godot;
using System;

public partial class MainMenu : Control
{
	private Button _btnMaths;
	private Button _btnWords;
	private Button _btnLeaderboard;
	private ColorRect _fadeOverlay;

	public override void _Ready()
	{
		// 1. Récupération des nœuds
		_btnMaths = GetNode<Button>("MarginContainer/VBoxContainer/ButtonsContainer/ButtonMaths");
		_btnWords = GetNode<Button>("MarginContainer/VBoxContainer/ButtonsContainer/ButtonWords");
		_btnLeaderboard = GetNode<Button>("MarginContainer/VBoxContainer/ButtonsContainer/ButtonLeaderboard");
		_fadeOverlay = GetNode<ColorRect>("FadeOverlay");

		// 2. Connexion des signaux
		_btnMaths.Pressed += OnMathsPressed;
		_btnWords.Pressed += OnWordsPressed;
		_btnLeaderboard.Pressed += OnLeaderboardPressed;

		// 3. Animation de fondu d'entrée (Noir vers Transparent)
		_fadeOverlay.Show();
		_fadeOverlay.Modulate = new Color(1, 1, 1, 1);
		
		Tween tween = CreateTween();
		tween.TweenProperty(_fadeOverlay, "modulate:a", 0.0f, 0.8f);
		tween.Finished += () => _fadeOverlay.Hide();
	}

	// --- LOGIQUE DES BOUTONS ---

	private void OnMathsPressed()
	{
		GD.Print("Lancement du puzzle Maths !");
		ChangeSceneWithFade("res://Scenes/MathLevel.tscn");
	}

	private void OnWordsPressed()
	{
		GD.Print("Lancement du puzzle Mots !");
		// Si la scène n'existe pas encore, ChangeSceneWithFade affichera une erreur propre
		ChangeSceneWithFade("res://Scenes/WordLevel.tscn");
	}

	private void OnLeaderboardPressed()
	{
		GD.Print("Ouverture du classement !");
		ChangeSceneWithFade("res://Scenes/Leaderboard.tscn");
	}

	// --- SYSTÈME DE TRANSITION PROFESSIONNEL ---

	private void ChangeSceneWithFade(string scenePath)
	{
		// Vérification si le fichier existe pour éviter un crash
		if (!FileAccess.FileExists(scenePath))
		{
			GD.PrintErr($"ERREUR : La scène à l'emplacement {scenePath} est introuvable !");
			return;
		}

		// On réactive le voile noir pour le fondu de sortie
		_fadeOverlay.Show();
		_fadeOverlay.Modulate = new Color(1, 1, 1, 0);

		Tween tween = CreateTween();
		tween.TweenProperty(_fadeOverlay, "modulate:a", 1.0f, 0.4f); // Transition rapide de 0.4s
		
		// Une fois l'écran noir, on change de scène
		tween.Finished += () => GetTree().ChangeSceneToFile(scenePath);
	}
}
