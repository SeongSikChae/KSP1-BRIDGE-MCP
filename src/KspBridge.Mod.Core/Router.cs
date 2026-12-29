using KspBridge.Shared;
using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Core
{
    /// <summary>Maps "module/op" to handlers and wraps results as {"ok":...}.</summary>
    public sealed class Router
    {
        private readonly Dictionary<string, RequestHandler> handlers = new Dictionary<string, RequestHandler>(StringComparer.Ordinal);
        private readonly Action<string> logError;

        public Router(Action<string> logError) => this.logError = logError;

        public IEnumerable<string> Routes => handlers.Keys;

        public void Add(string route, RequestHandler handler)
        {
            if (handlers.ContainsKey(route))
                throw new InvalidOperationException("Duplicate route " + route);
            handlers[route] = handler;
        }

        public string Handle(string route, string body)
        {
            if (!handlers.TryGetValue(route, out RequestHandler handler))
                return Error(ErrorCodes.UnknownRoute, "Unknown route /api/" + route);
            try
            {
                Dictionary<string, object> args;
                try
                {
                    args = Json.ParseObject(body);
                }
                catch (FormatException ex)
                {
                    return Error(ErrorCodes.BadRequest, "Invalid JSON body: " + ex.Message);
                }
                object data = handler(args);
                return Json.Write(new Dictionary<string, object> { ["ok"] = true, ["data"] = data });
            }
            catch (BridgeException ex)
            {
                return Error(ex.Code, ex.Message);
            }
            catch (Exception ex)
            {
                logError?.Invoke("handler " + route + " failed: " + ex);
                return Error(ErrorCodes.Internal, ex.GetType().Name + ": " + ex.Message);
            }
        }

        public static string Error(string code, string message)
            => Json.Write(new Dictionary<string, object>
            {
                ["ok"] = false,
                ["error"] = new Dictionary<string, object> { ["code"] = code, ["message"] = message },
            });
    }

    /// <summary>Step types registered by modules.</summary>
    public sealed class StepRegistry
    {
        private readonly Dictionary<string, IStepType> types = new Dictionary<string, IStepType>(StringComparer.Ordinal);

        public IEnumerable<IStepType> Types => types.Values;

        public void Add(IStepType type)
        {
            if (types.ContainsKey(type.Name))
                throw new InvalidOperationException("Duplicate step type " + type.Name);
            types[type.Name] = type;
        }

        public IStepType Find(string name) => name != null && types.TryGetValue(name, out IStepType type) ? type : null;
    }

    /// <summary>One registered guard: how to make it for a plan.</summary>
    internal sealed class GuardRegistration
    {
        public GuardRegistration(int priority, Func<IGuardedPlan, IPlanGuard> create)
        {
            Priority = priority;
            Create = create;
        }

        public int Priority { get; }

        public Func<IGuardedPlan, IPlanGuard> Create { get; }
    }

    /// <summary>Plan guards registered by modules, in the order they are asked (priority, then registration).</summary>
    public sealed class GuardRegistry
    {
        private readonly List<GuardRegistration> guards = new List<GuardRegistration>();
        private readonly Dictionary<string, GuardOption> options = new Dictionary<string, GuardOption>(StringComparer.Ordinal);

        internal IReadOnlyList<GuardRegistration> Guards => guards;

        /// <summary>Every abort_on key of the registered guards.</summary>
        public IEnumerable<GuardOption> Options => options.Values;

        /// <summary>A guard that keeps nothing per plan: every running plan gets this object.</summary>
        public void Add(IPlanGuard shared) => Add(shared.Options, shared.Priority, _ => shared);

        /// <summary>A guard that <paramref name="create"/> makes for each plan when it starts running.</summary>
        public void Add(IReadOnlyList<GuardOption> options, int priority, Func<IGuardedPlan, IPlanGuard> create)
        {
            foreach (GuardOption option in options)
            {
                if (this.options.ContainsKey(option.Key))
                    throw new InvalidOperationException("Duplicate guard option " + option.Key);
            }
            foreach (GuardOption option in options)
                this.options[option.Key] = option;
            int index = guards.FindIndex(g => g.Priority > priority);
            guards.Insert(index < 0 ? guards.Count : index, new GuardRegistration(priority, create));
        }
    }
}
