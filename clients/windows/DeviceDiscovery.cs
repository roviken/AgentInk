using System;
using System.Collections.Generic;
using System.Drawing;
using System.IO;
using System.IO.Ports;
using System.Linq;
using System.Threading.Tasks;
using System.Web.Script.Serialization;
using System.Windows.Forms;
using Windows.Devices.Bluetooth.Advertisement;

internal static class DeviceDiscovery
{
    internal static async Task<string> ReadAsync()
    {
        string[] ports = SerialPort.GetPortNames().OrderBy(name => name).ToArray();
        var names = new Dictionary<ulong, string>();
        string error = null;
        try
        {
            var found = new TaskCompletionSource<bool>(TaskCreationOptions.RunContinuationsAsynchronously);
            var watcher = new BluetoothLEAdvertisementWatcher { ScanningMode = BluetoothLEScanningMode.Active };
            Windows.Foundation.TypedEventHandler<BluetoothLEAdvertisementWatcher, BluetoothLEAdvertisementReceivedEventArgs> handler = (s, e) =>
            {
                string name = e.Advertisement.LocalName;
                if (e.Advertisement.ServiceUuids.Contains(new Guid("47b10000-1711-4aa0-aabb-001122334455"))) name = "EInkMonitor";
                if (!String.IsNullOrWhiteSpace(name))
                {
                    lock (names) names[e.BluetoothAddress] = name;
                    if (name.StartsWith("EInkMonitor", StringComparison.OrdinalIgnoreCase)) found.TrySetResult(true);
                }
            };
            watcher.Received += handler;
            try
            {
                watcher.Start();
                if (await Task.WhenAny(found.Task, Task.Delay(6000)).ConfigureAwait(false) == found.Task)
                    await Task.Delay(300).ConfigureAwait(false);
                if (watcher.Status == BluetoothLEAdvertisementWatcherStatus.Aborted)
                    error = "Windows 无法完成蓝牙扫描，请检查蓝牙开关与权限。";
            }
            finally
            {
                if (watcher.Status == BluetoothLEAdvertisementWatcherStatus.Started) watcher.Stop();
                watcher.Received -= handler;
            }
        }
        catch (Exception ex) { error = "蓝牙扫描不可用：" + ex.Message; }
        string[] devices;
        lock (names) devices = names.Values.Distinct().OrderBy(name => name).ToArray();
        lock (names) return new JavaScriptSerializer().Serialize(new { type = "devices", ports, bluetooth = devices, candidates = names.Where(p => p.Value.StartsWith("EInkMonitor", StringComparison.OrdinalIgnoreCase)).Select(p => new {id=p.Key.ToString("X12"),name=p.Value}).ToArray(), error });
    }
}
