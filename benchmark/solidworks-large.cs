// Builds an assembly of COUNT components from eight parts with many holes, opens it again, and times
// the usual steps. Drives the running SOLIDWORKS; solidworks-large.sh compiles and starts it.
// The time of an empty call between the two programs is subtracted from the drawing times.
using System;
using System.Diagnostics;
using System.Linq;
using System.Runtime.InteropServices;
using SolidWorks.Interop.sldworks;

class LargeAssembly
{
    const int Part = 1, Assembly = 2, Silent = 1, PartTemplate = 8, AssemblyTemplate = 9;
    static ISldWorks sw;
    static string dir;
    static int error, warning;

    static string PartPath(int i) { return dir + "\\large-" + i % 8 + ".SLDPRT"; }

    static double Seconds(Action step)
    {
        var watch = Stopwatch.StartNew();
        step();
        return watch.Elapsed.TotalSeconds;
    }

    static double Median(int count, Action step)
    {
        return Enumerable.Range(0, count).Select(i => Seconds(step) * 1000).OrderBy(x => x).ElementAt(count / 2);
    }

    static void MakePart(int p)
    {
        var doc = (IModelDoc2)sw.NewDocument(sw.GetUserPreferenceStringValue(PartTemplate), 0, 0, 0);
        var sketch = doc.SketchManager;
        int holes = 8 + p * 4;

        // the name of the plane depends on the language, its place in the tree does not
        var feature = (IFeature)doc.FirstFeature();
        while (feature.GetTypeName2() != "RefPlane") feature = (IFeature)feature.GetNextFeature();
        feature.Select2(false, 0);
        sketch.InsertSketch(true);
        sketch.AddToDB = true;
        if (p % 2 == 0)
        {
            sketch.CreateCircleByRadius(0, 0, 0, 0.04);
            sketch.CreateCircleByRadius(0, 0, 0, 0.012);
            for (int i = 0; i < holes; i++)
                sketch.CreateCircleByRadius(0.03 * Math.Cos(2 * Math.PI * i / holes), 0.03 * Math.Sin(2 * Math.PI * i / holes), 0, 0.0022);
        }
        else
        {
            sketch.CreateCornerRectangle(-0.04, -0.03, 0, 0.04, 0.03, 0);
            for (int i = 0; i < holes; i++)
                sketch.CreateCircleByRadius(-0.035 + 0.01 * (i % 8), -0.024 + 0.01 * (i / 8), 0, 0.003);
        }
        sketch.AddToDB = false;
        if (doc.FeatureManager.FeatureExtrusion2(true, false, false, 0, 0, 0.01 + p * 0.003, 0.01, false, false, false, false,
                                                 0, 0, false, false, false, false, true, true, true, 0, 0, false) == null)
            throw new Exception("part " + p + " could not be made");
        doc.Extension.SaveAs(PartPath(p), 0, Silent, null, ref error, ref warning);
    }

    static void MakeAssembly(int count)
    {
        var doc = (IModelDoc2)sw.NewDocument(sw.GetUserPreferenceStringValue(AssemblyTemplate), 0, 0, 0);
        var names = new string[count];
        var systems = new string[count];
        var places = new double[16 * count];

        for (int i = 0; i < count; i++)
        {
            int o = 16 * i;
            names[i] = PartPath(i);
            systems[i] = "";
            places[o] = places[o + 4] = places[o + 8] = places[o + 12] = 1;
            places[o + 9] = 0.1 * (i % 10);
            places[o + 10] = 0.1 * (i / 10 % 10);
            places[o + 11] = 0.06 * (i / 100);
        }
        ((IAssemblyDoc)doc).AddComponents3(names, places, systems);
        doc.Extension.SaveAs(dir + "\\large.SLDASM", 0, Silent, null, ref error, ref warning);
    }

    static int Main(string[] args)
    {
        int count = int.Parse(args[1]);
        dir = args[0];
        sw = (ISldWorks)Marshal.GetActiveObject("SldWorks.Application");
        if (sw.GetFirstDocument() != null)
        {
            Console.WriteLine("Close all documents in SOLIDWORKS first.");
            return 1;
        }

        Console.WriteLine("make 8 parts            {0,7:F1} s", Seconds(() => { for (int p = 0; p < 8; p++) MakePart(p); }));
        Console.WriteLine("add components and save {0,7:F1} s", Seconds(() => MakeAssembly(count)));
        sw.CloseAllDocuments(true);
        Console.WriteLine("open the assembly       {0,7:F1} s", Seconds(() => sw.OpenDoc6(dir + "\\large.SLDASM", Assembly, Silent, "", ref error, ref warning)));

        var doc = (IModelDoc2)sw.ActiveDoc;
        var assembly = (IAssemblyDoc)doc;
        Console.WriteLine("load all parts fully    {0,7:F1} s", Seconds(() => assembly.ResolveAllLightWeightComponents(false)));
        Console.WriteLine("rebuild everything      {0,7:F1} s", Seconds(() => doc.ForceRebuild3(false)));
        Console.WriteLine("components              {0,7}", assembly.GetComponentCount(true));

        var view = (IModelView)doc.ActiveView;
        double scale, call = Median(200, () => { scale = view.Scale2; });
        foreach (int mode in new[] { 4, 5 })
        {
            view.DisplayMode = mode;
            doc.ShowNamedView2("*Isometric", 7);
            doc.ViewZoomtofit2();
            view.GraphicsRedraw(null);
            Console.WriteLine("{0}  redraw {1,5:F1} ms, rotate {2,5:F1} ms", mode == 4 ? "shaded           " : "shaded with edges",
                              Median(40, () => view.GraphicsRedraw(null)) - call, Median(40, () => view.RotateAboutCenter(0.02, 0.05)) - call);
        }
        return assembly.GetComponentCount(true) == count ? 0 : 1;
    }
}
