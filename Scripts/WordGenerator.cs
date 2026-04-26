using Godot;
using System;
using System.Collections.Generic;
using System.Threading.Tasks;

public enum WordMode
{
    FillIn,    // Mode A: Mots à trous (Fill-in-the-Blanks)
    Search     // Mode B: Chercheur de mots (Word Search)
}

[GlobalClass]
public partial class WordGenerator : RefCounted
{
    private struct WordCategory
    {
        public string Name;
        public List<string> Words;
        public bool IsLoaded;
    }

    private struct PlacedWord
    {
        public int X, Y;
        public string Word;
        public bool IsHorizontal;
        public List<Vector2I> HolePositions;
    }

    private Dictionary<string, WordCategory> _categories = new();
    private string[,] _solutionGrid;
    private string[,] _playGrid;
    private int _width = 11;
    private int _height = 11;
    private Random _rand = new Random();
    private List<PlacedWord> _placedWords = new();

    // État du chargement asynchrone
    private bool _isInitialized = false;
    private List<string> _availableCategories = new();

    public bool IsInitialized => _isInitialized;

    /// <summary>
    /// Génère un word search de façon synchrone (GDScript / premier chargement mobile).
    /// </summary>
    public bool GenerateWordSearchBlocking(int wordCount, int difficulty)
    {
        try
        {
            return GenerateWordSearchAsync(wordCount, difficulty).GetAwaiter().GetResult();
        }
        catch (Exception ex)
        {
            GD.PrintErr($"GenerateWordSearchBlocking: {ex.Message}");
            return false;
        }
    }

    /// <summary>Génère un puzzle mots croisés / à trous de façon synchrone (GDScript / mobile).</summary>
    public bool GeneratePuzzleBlocking(int wordCount, int holesPerWord)
    {
        try
        {
            return GeneratePuzzleAsync(wordCount, holesPerWord).GetAwaiter().GetResult();
        }
        catch (Exception ex)
        {
            GD.PrintErr($"GeneratePuzzleBlocking: {ex.Message}");
            return false;
        }
    }

    /// <summary>
    /// Initialise le générateur avec chargement asynchrone des catégories
    /// </summary>
    public async Task<bool> InitializeAsync()
    {
        if (_isInitialized) return true;

        try
        {
            // Charger l'index des catégories
            var indexFile = FileAccess.Open("res://Data/words/index.json", FileAccess.ModeFlags.Read);
            if (indexFile == null)
            {
                GD.PrintErr("Impossible de charger l'index des mots");
                return false;
            }

            var json = new Json();
            var parseResult = json.Parse(indexFile.GetAsText());
            indexFile.Close();

            if (parseResult != Error.Ok)
            {
                GD.PrintErr("Erreur parsing index.json");
                return false;
            }

            var data = json.Data.AsGodotDictionary();
            var categoriesData = data["categories"].AsGodotDictionary();

            // Précharger les catégories disponibles
            foreach (var categoryKey in categoriesData.Keys)
            {
                var categoryName = categoryKey.AsString();
                var categoryInfo = categoriesData[categoryKey].AsGodotDictionary();
                
                _availableCategories.Add(categoryName);
                _categories[categoryName] = new WordCategory
                {
                    Name = categoryName,
                    Words = new List<string>(),
                    IsLoaded = false
                };
            }

            // Charger immédiatement une catégorie aléatoire pour le démarrage
            var randomCategory = _availableCategories[_rand.Next(_availableCategories.Count)];
            await LoadCategoryAsync(randomCategory);

            _isInitialized = true;
            GD.Print($"WordGenerator initialisé avec {_availableCategories.Count} catégories");
            return true;
        }
        catch (Exception ex)
        {
            GD.PrintErr($"Erreur initialisation WordGenerator: {ex.Message}");
            return false;
        }
    }

    /// <summary>
    /// Charge une catégorie de mots de manière asynchrone
    /// </summary>
    private async Task LoadCategoryAsync(string categoryName)
    {
        if (_categories[categoryName].IsLoaded) return;

        try
        {
            // Charger le chunk de la catégorie
            var chunkFile = FileAccess.Open($"res://Data/words/chunks/{categoryName.ToLower()}.json", FileAccess.ModeFlags.Read);
            if (chunkFile == null) return;

            var json = new Json();
            var parseResult = json.Parse(chunkFile.GetAsText());
            chunkFile.Close();

            if (parseResult != Error.Ok) return;

            var data = json.Data.AsGodotDictionary();
            var wordsArray = data["words"].AsGodotArray();

            var category = _categories[categoryName];
            category.Words.Clear();
            
            foreach (var word in wordsArray)
            {
                category.Words.Add(word.AsString());
            }

            category.IsLoaded = true;
            GD.Print($"Catégorie '{categoryName}' chargée: {category.Words.Count} mots");
        }
        catch (Exception ex)
        {
            GD.PrintErr($"Erreur chargement catégorie {categoryName}: {ex.Message}");
        }
    }

    /// <summary>
    /// Génère un puzzle de mots croisés
    /// </summary>
    public async Task<bool> GeneratePuzzleAsync(int wordCount, int holesPerWord)
    {
        if (!_isInitialized)
        {
            var initResult = await InitializeAsync();
            if (!initResult) return false;
        }

        // Choisir une catégorie aléatoire et la charger si besoin
        var randomCategory = _availableCategories[_rand.Next(_availableCategories.Count)];
        await LoadCategoryAsync(randomCategory);

        var category = _categories[randomCategory];
        if (category.Words.Count < wordCount)
        {
            GD.PrintErr($"Pas assez de mots dans la catégorie {randomCategory}");
            return false;
        }

        ClearGrids();
        _placedWords.Clear();

        // Sélectionner les mots pour ce puzzle
        var selectedWords = new List<string>();
        var wordsCopy = new List<string>(category.Words);
        
        for (int i = 0; i < wordCount && wordsCopy.Count > 0; i++)
        {
            var wordIndex = _rand.Next(wordsCopy.Count);
            selectedWords.Add(wordsCopy[wordIndex]);
            wordsCopy.RemoveAt(wordIndex);
        }

        // Placer les mots dans la grille
        foreach (var word in selectedWords)
        {
            if (!PlaceWord(word))
            {
                GD.PrintErr($"Impossible de placer le mot: {word}");
            }
        }

        // Copier la grille solution vers la grille de jeu
        for (int x = 0; x < _width; x++)
        {
            for (int y = 0; y < _height; y++)
            {
                _playGrid[x, y] = _solutionGrid[x, y];
            }
        }

        return true;
    }

    /// <summary>
    /// Place un mot dans la grille
    /// </summary>
    private bool PlaceWord(string word)
    {
        var attempts = 0;
        var maxAttempts = 100;

        while (attempts < maxAttempts)
        {
            attempts++;

            // Si c'est le premier mot, le placer au centre
            if (_placedWords.Count == 0)
            {
                var startX = (_width - word.Length) / 2;
                var startY = _height / 2;
                
                if (CanPlaceWord(startX, startY, word, true))
                {
                    PlaceWordAt(startX, startY, word, true);
                    return true;
                }
                continue;
            }

            // Pour les mots suivants, essayer de croiser avec un mot existant
            var existingWord = _placedWords[_rand.Next(_placedWords.Count)];
            var intersectionChar = GetRandomCharFromWord(existingWord.Word);
            var intersectionPos = existingWord.Word.IndexOf(intersectionChar);

            var isHorizontal = !existingWord.IsHorizontal;
            var positions = GetPossibleIntersectionPositions(existingWord, intersectionPos, isHorizontal, word);

            foreach (var pos in positions)
            {
                if (CanPlaceWord(pos.X, pos.Y, word, isHorizontal))
                {
                    PlaceWordAt(pos.X, pos.Y, word, isHorizontal);
                    return true;
                }
            }
        }

        return false;
    }

    /// <summary>
    /// Vérifie si un mot peut être placé à une position donnée
    /// </summary>
    private bool CanPlaceWord(int startX, int startY, string word, bool isHorizontal)
    {
        var dx = isHorizontal ? 1 : 0;
        var dy = isHorizontal ? 0 : 1;

        for (int i = 0; i < word.Length; i++)
        {
            var x = startX + (i * dx);
            var y = startY + (i * dy);

            if (x < 0 || x >= _width || y < 0 || y >= _height)
                return false;

            var currentChar = _solutionGrid[x, y];
            if (currentChar != "" && currentChar != word[i].ToString())
                return false;

            // Vérifier que les cases adjacentes sont vides (pas de collisions)
            if (currentChar == "")
            {
                for (int adjX = -1; adjX <= 1; adjX++)
                {
                    for (int adjY = -1; adjY <= 1; adjY++)
                    {
                        if (adjX == 0 && adjY == 0) continue;
                        var checkX = x + adjX;
                        var checkY = y + adjY;
                        
                        if (checkX >= 0 && checkX < _width && checkY >= 0 && checkY < _height)
                        {
                            if (_solutionGrid[checkX, checkY] != "")
                                return false;
                        }
                    }
                }
            }
        }

        return true;
    }

    /// <summary>
    /// Place effectivement le mot dans la grille
    /// </summary>
    private void PlaceWordAt(int startX, int startY, string word, bool isHorizontal)
    {
        var dx = isHorizontal ? 1 : 0;
        var dy = isHorizontal ? 0 : 1;
        var holePositions = new List<Vector2I>();

        for (int i = 0; i < word.Length; i++)
        {
            var x = startX + (i * dx);
            var y = startY + (i * dy);
            _solutionGrid[x, y] = word[i].ToString();
        }

        // Créer 1-3 trous aléatoires dans le mot
        var holesCount = Math.Min(3, Math.Max(1, word.Length / 3));
        var wordIndices = new List<int>();
        for (int i = 0; i < word.Length; i++)
            wordIndices.Add(i);

        for (int i = 0; i < holesCount && wordIndices.Count > 0; i++)
        {
            var holeIndex = _rand.Next(wordIndices.Count);
            var charIndex = wordIndices[holeIndex];
            wordIndices.RemoveAt(holeIndex);

            var holeX = startX + (charIndex * dx);
            var holeY = startY + (charIndex * dy);
            holePositions.Add(new Vector2I(holeX, holeY));
        }

        _placedWords.Add(new PlacedWord
        {
            X = startX,
            Y = startY,
            Word = word,
            IsHorizontal = isHorizontal,
            HolePositions = holePositions
        });
    }

    /// <summary>
    /// Extrait les lettres des trous pour le système de Drag & Drop
    /// </summary>
    public Godot.Collections.Array ExtractPuzzlePieces()
    {
        var extracted = new Godot.Collections.Array();

        foreach (var placedWord in _placedWords)
        {
            foreach (var holePos in placedWord.HolePositions)
            {
                var letter = _solutionGrid[holePos.X, holePos.Y];
                if (letter != "")
                {
                    extracted.Add(letter);
                    _playGrid[holePos.X, holePos.Y] = "HOLE";
                }
            }
        }

        // Mélanger les lettres extraites
        var shuffled = new List<string>();
        foreach (var item in extracted)
            shuffled.Add(item.AsString());

        for (int i = 0; i < shuffled.Count - 1; i++)
        {
            var j = _rand.Next(i, shuffled.Count);
            (shuffled[i], shuffled[j]) = (shuffled[j], shuffled[i]);
        }

        var result = new Godot.Collections.Array();
        foreach (var letter in shuffled)
            result.Add(letter);

        return result;
    }

    /// <summary>
    /// Retourne les données de la grille pour GDScript
    /// </summary>
    public Godot.Collections.Dictionary GetGridData()
    {
        var data = new Godot.Collections.Dictionary();
        for (int y = 0; y < _height; y++)
        {
            var row = new Godot.Collections.Array();
            for (int x = 0; x < _width; x++)
                row.Add(_playGrid[x, y]);
            data[y] = row;
        }
        return data;
    }

    /// <summary>
    /// Vérifie si une réponse est correcte
    /// </summary>
    public bool VerifyAnswer(int x, int y, string answer)
    {
        var expected = _solutionGrid[x, y];
        if (expected == answer) return true;
        if (string.IsNullOrEmpty(expected) || string.IsNullOrEmpty(answer)) return false;
        return string.Equals(expected, answer, StringComparison.OrdinalIgnoreCase);
    }

    #region Méthodes utilitaires

    private void ClearGrids()
    {
        _solutionGrid = new string[_width, _height];
        _playGrid = new string[_width, _height];

        for (int x = 0; x < _width; x++)
        {
            for (int y = 0; y < _height; y++)
            {
                _solutionGrid[x, y] = "";
                _playGrid[x, y] = "";
            }
        }
    }

    private char GetRandomCharFromWord(string word)
    {
        return word[_rand.Next(word.Length)];
    }

    private List<Vector2I> GetPossibleIntersectionPositions(PlacedWord existingWord, int intersectionPos, bool newIsHorizontal, string newWord)
    {
        var positions = new List<Vector2I>();

        var existingDx = existingWord.IsHorizontal ? 1 : 0;
        var existingDy = existingWord.IsHorizontal ? 0 : 1;
        var intersectionX = existingWord.X + (intersectionPos * existingDx);
        var intersectionY = existingWord.Y + (intersectionPos * existingDy);

        // Calculer où le nouveau mot doit intersecter
        for (int i = 0; i < newWord.Length; i++)
        {
            if (newWord[i] == existingWord.Word[intersectionPos])
            {
                var newDx = newIsHorizontal ? 1 : 0;
                var newDy = newIsHorizontal ? 0 : 1;
                var startX = intersectionX - (i * newDx);
                var startY = intersectionY - (i * newDy);

                positions.Add(new Vector2I(startX, startY));
            }
        }

        return positions;
    }

    #endregion

    #region Word Search Mode (Mode B)

    private List<PlacedWord> _searchWords = new();
    private int _gridSize = 10;

    /// <summary>
    /// Détermine aléatoirement le mode de jeu
    /// </summary>
    public WordMode GetRandomMode()
    {
        return _rand.Next(2) == 0 ? WordMode.FillIn : WordMode.Search;
    }

    /// <summary>
    /// Génère une grille Word Search pure (10x10 ou plus selon difficulté)
    /// </summary>
    public async Task<bool> GenerateWordSearchAsync(int wordCount, int difficulty)
    {
        if (!_isInitialized)
        {
            var initResult = await InitializeAsync();
            if (!initResult) return false;
        }

        // Taille de grille selon difficulté: 10, 12, ou 15
        _gridSize = 10 + (difficulty * 2);
        _width = _gridSize;
        _height = _gridSize;

        // Choisir une catégorie
        var randomCategory = _availableCategories[_rand.Next(_availableCategories.Count)];
        await LoadCategoryAsync(randomCategory);
        var category = _categories[randomCategory];

        if (category.Words.Count < wordCount)
            return false;

        ClearGrids();
        _searchWords.Clear();

        // Sélectionner les mots
        var selectedWords = new List<string>();
        var wordsCopy = new List<string>(category.Words);
        
        for (int i = 0; i < wordCount && wordsCopy.Count > 0; i++)
        {
            var wordIndex = _rand.Next(wordsCopy.Count);
            selectedWords.Add(wordsCopy[wordIndex].ToUpper());
            wordsCopy.RemoveAt(wordIndex);
        }

        // Placer les mots dans toutes les directions
        foreach (var word in selectedWords)
        {
            if (!TryPlaceWordSearch(word))
            {
                GD.PrintErr($"Impossible de placer le mot dans WordSearch: {word}");
            }
        }

        // Remplir les cases vides avec des lettres aléatoires
        FillEmptyCells();

        // Copier vers playGrid
        for (int x = 0; x < _width; x++)
            for (int y = 0; y < _height; y++)
                _playGrid[x, y] = _solutionGrid[x, y];

        return _searchWords.Count > 0;
    }

    private bool TryPlaceWordSearch(string word)
    {
        var directions = new List<(int dx, int dy)>
        {
            (1, 0),   // Horizontal droite
            (0, 1),   // Vertical bas
            (1, 1),   // Diagonal bas-droite
            (-1, 1),  // Diagonal bas-gauche
            (-1, 0),  // Horizontal gauche
            (0, -1),  // Vertical haut
            (-1, -1), // Diagonal haut-gauche
            (1, -1)   // Diagonal haut-droite
        };

        // Mélanger les directions
        for (int i = 0; i < directions.Count; i++)
        {
            var j = _rand.Next(i, directions.Count);
            (directions[i], directions[j]) = (directions[j], directions[i]);
        }

        var attempts = 0;
        while (attempts < 100)
        {
            attempts++;
            var dir = directions[_rand.Next(directions.Count)];
            var startX = _rand.Next(_width);
            var startY = _rand.Next(_height);

            if (CanPlaceWordSearch(startX, startY, word, dir.dx, dir.dy))
            {
                PlaceWordSearch(startX, startY, word, dir.dx, dir.dy);
                return true;
            }
        }
        return false;
    }

    private bool CanPlaceWordSearch(int startX, int startY, string word, int dx, int dy)
    {
        for (int i = 0; i < word.Length; i++)
        {
            var x = startX + (i * dx);
            var y = startY + (i * dy);

            if (x < 0 || x >= _width || y < 0 || y >= _height)
                return false;

            var current = _solutionGrid[x, y];
            if (current != "" && current != word[i].ToString())
                return false;
        }
        return true;
    }

    private void PlaceWordSearch(int startX, int startY, string word, int dx, int dy)
    {
        var positions = new List<Vector2I>();

        for (int i = 0; i < word.Length; i++)
        {
            var x = startX + (i * dx);
            var y = startY + (i * dy);
            _solutionGrid[x, y] = word[i].ToString();
            positions.Add(new Vector2I(x, y));
        }

        _searchWords.Add(new PlacedWord
        {
            X = startX,
            Y = startY,
            Word = word,
            IsHorizontal = dx != 0,
            HolePositions = positions
        });
    }

    private void FillEmptyCells()
    {
        for (int x = 0; x < _width; x++)
        {
            for (int y = 0; y < _height; y++)
            {
                if (_solutionGrid[x, y] == "")
                {
                    _solutionGrid[x, y] = ((char)('A' + _rand.Next(26))).ToString();
                }
            }
        }
    }

    /// <summary>
    /// Retourne les mots à trouver pour le mode Word Search
    /// </summary>
    public Godot.Collections.Array GetSearchWords()
    {
        var result = new Godot.Collections.Array();
        foreach (var word in _searchWords)
        {
            var dict = new Godot.Collections.Dictionary();
            dict["word"] = word.Word;
            dict["found"] = false;
            result.Add(dict);
        }
        return result;
    }

    /// <summary>
    /// Vérifie si une séquence de positions forme un mot valide
    /// </summary>
    public bool CheckWordSelection(Godot.Collections.Array positions)
    {
        return !string.IsNullOrEmpty(MatchSearchSelection(positions));
    }

    /// <summary>Retourne le mot canonique trouvé (majuscules) ou chaîne vide.</summary>
    public string MatchSearchSelection(Godot.Collections.Array positions)
    {
        if (positions.Count == 0) return "";

        var selectedWord = "";
        foreach (var pos in positions)
        {
            var vec = pos.AsVector2I();
            selectedWord += _solutionGrid[vec.X, vec.Y];
        }

        foreach (var placed in _searchWords)
        {
            if (placed.Word == selectedWord || placed.Word == ReverseString(selectedWord))
                return placed.Word;
        }
        return "";
    }

    private string ReverseString(string s)
    {
        var chars = s.ToCharArray();
        Array.Reverse(chars);
        return new string(chars);
    }

    /// <summary>
    /// Marque un mot comme trouvé
    /// </summary>
    public void MarkWordAsFound(string word)
    {
        for (int i = 0; i < _searchWords.Count; i++)
        {
            if (_searchWords[i].Word == word)
            {
                var w = _searchWords[i];
                // Marquer comme trouvé en vidant la liste des positions
                w.HolePositions.Clear();
                _searchWords[i] = w;
                break;
            }
        }
    }

    #endregion
}
