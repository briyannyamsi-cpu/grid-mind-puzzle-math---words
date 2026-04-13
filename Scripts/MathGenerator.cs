using Godot;
using System;
using System.Collections.Generic;

public partial class MathGenerator : RefCounted
{
	private string[,] _solutionGrid;
	private string[,] _playGrid;
	private int _width;
	private int _height;
	private Random _rand = new Random();

	private class PlacedNumber { public int X, Y, Value; public bool IsHorizontal; }
	private List<PlacedNumber> _placedNumbers = new List<PlacedNumber>();

	public void Initialize(int width, int height)
	{
		_width = width;
		_height = height;
		_solutionGrid = new string[width, height];
		_playGrid = new string[width, height];
		ClearGrids();
	}

	private void ClearGrids()
	{
		for (int x = 0; x < _width; x++)
			for (int y = 0; y < _height; y++)
			{
				_solutionGrid[x, y] = "";
				_playGrid[x, y] = "";
			}
	}

	public void GenerateAdvancedPuzzle(int targetEquations, int maxVal)
	{
		ClearGrids();
		_placedNumbers.Clear();

		// Amorce au centre
		int startX = 1;
		int startY = _height / 2;
		WriteEquation(startX, startY, 10, "+", 5, 15, true); 
		
		int equationsPlaced = 1;
		int attempts = 0;

		while (equationsPlaced < targetEquations && attempts < 2000)
		{
			attempts++;
			if (_placedNumbers.Count == 0) break;

			PlacedNumber intersect = _placedNumbers[_rand.Next(_placedNumbers.Count)];
			bool newIsHorizontal = !intersect.IsHorizontal;

			int a = intersect.Value;
			int b = 0, c = 0;
			string op = "";
			int opChoice = _rand.Next(4); 

			if (opChoice == 0) { op = "+"; b = _rand.Next(1, maxVal); c = a + b; }
			else if (opChoice == 1) { 
				op = "-"; 
				b = (a <= 1) ? 1 : _rand.Next(1, a); 
				c = a - b; 
			}
			else if (opChoice == 2) { op = "x"; b = _rand.Next(1, 11); c = a * b; }
			else { 
				op = "/";
				List<int> divisors = new List<int>();
				for (int i = 1; i <= a; i++) if (a % i == 0) divisors.Add(i);
				b = divisors[_rand.Next(divisors.Count)];
				c = a / b;
			}

			int dx = newIsHorizontal ? 1 : 0;
			int dy = newIsHorizontal ? 0 : 1;

			// On vérifie si on peut placer l'opérateur, le second chiffre, le "=" et le résultat
			if (CanPlaceEquationPart(intersect.X + dx, intersect.Y + dy, dx, dy))
			{
				_solutionGrid[intersect.X + dx, intersect.Y + dy] = op;
				_solutionGrid[intersect.X + (dx * 2), intersect.Y + (dy * 2)] = b.ToString();
				_solutionGrid[intersect.X + (dx * 3), intersect.Y + (dy * 3)] = "=";
				_solutionGrid[intersect.X + (dx * 4), intersect.Y + (dy * 4)] = c.ToString();

				_placedNumbers.Add(new PlacedNumber { X = intersect.X + (dx * 2), Y = intersect.Y + (dy * 2), Value = b, IsHorizontal = newIsHorizontal });
				_placedNumbers.Add(new PlacedNumber { X = intersect.X + (dx * 4), Y = intersect.Y + (dy * 4), Value = c, IsHorizontal = newIsHorizontal });

				equationsPlaced++;
			}
		}

		for (int x = 0; x < _width; x++)
			for (int y = 0; y < _height; y++)
				_playGrid[x, y] = _solutionGrid[x, y];
	}

	public Godot.Collections.Array ExtractPuzzlePieces(int numberOfHoles)
	{
		Godot.Collections.Array extracted = new Godot.Collections.Array();
		int holesMade = 0;
		int guard = 0;

		while (holesMade < numberOfHoles && guard < 2000)
		{
			guard++;
			int rx = _rand.Next(_width);
			int ry = _rand.Next(_height);

			string val = _playGrid[rx, ry];
			if (val != "" && val != "+" && val != "-" && val != "x" && val != "/" && val != "=" && val != "HOLE")
			{
				extracted.Add(val);
				_playGrid[rx, ry] = "HOLE";
				holesMade++;
			}
		}
		return extracted;
	}

	public Godot.Collections.Dictionary GetGridData()
	{
		var data = new Godot.Collections.Dictionary();
		for (int y = 0; y < _height; y++)
		{
			var row = new Godot.Collections.Array();
			for (int x = 0; x < _width; x++) row.Add(_playGrid[x, y]);
			data[y] = row;
		}
		return data;
	}

	public bool VerifyAnswer(int x, int y, string answer)
	{
		return _solutionGrid[x, y] == answer;
	}

	private bool CanPlaceEquationPart(int startX, int startY, int dx, int dy)
	{
		for (int i = 0; i < 4; i++)
		{
			int cx = startX + (dx * i);
			int cy = startY + (dy * i);
			if (cx < 0 || cx >= _width || cy < 0 || cy >= _height) return false;
			if (_solutionGrid[cx, cy] != "") return false;
		}
		return true;
	}

	private void WriteEquation(int x, int y, int a, string op, int b, int c, bool horiz)
	{
		int dx = horiz ? 1 : 0;
		int dy = horiz ? 0 : 1;
		_solutionGrid[x, y] = a.ToString();
		_solutionGrid[x + dx, y + dy] = op;
		_solutionGrid[x + (dx * 2), y + (dy * 2)] = b.ToString();
		_solutionGrid[x + (dx * 3), y + (dy * 3)] = "=";
		_solutionGrid[x + (dx * 4), y + (dy * 4)] = c.ToString();

		_placedNumbers.Add(new PlacedNumber { X = x, Y = y, Value = a, IsHorizontal = horiz });
		_placedNumbers.Add(new PlacedNumber { X = x + (dx * 2), Y = y + (dy * 2), Value = b, IsHorizontal = horiz });
		_placedNumbers.Add(new PlacedNumber { X = x + (dx * 4), Y = y + (dy * 4), Value = c, IsHorizontal = horiz });
	}
}
