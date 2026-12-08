package llua;

#if !cpp
#error 'LuaJIT supports only C++ target platforms.'
#end
import haxe.DynamicAccess;
import llua.Macro.*;
import llua.State;
import llua.Lua;

class Convert {
	public static var enableUnsupportedTraces:Bool = false;

	public static function toLua(l:State, val:Dynamic):Bool {
		switch (Type.typeof(val)) {
			case TNull:
				Lua.pushnil(l);
			case TInt:
				Lua.pushinteger(l, cast(val, Int));
			case TFloat:
				Lua.pushnumber(l, cast(val, Float));
			case TBool:
				Lua.pushboolean(l, val);
			case TClass(Array):
				arrayToLua(l, val);
			case TClass(haxe.ds.ObjectMap) | TClass(haxe.ds.StringMap):
				var map:Map<String, Dynamic> = val;
				Lua.createtable(l, 0, Lambda.count(map));
				for (key => value in map) {
					Lua.pushstring(l, Std.isOfType(key, String) ? key : Std.string(key));
					toLua(l, value);
					Lua.settable(l, -3);
				}
			case TClass(String):
				Lua.pushstring(l, cast(val, String));
			case TObject:
				var fields:Array<String> = Reflect.fields(val);
				Lua.createtable(l, 0, fields.length);
				for (key in fields) {
					Lua.pushstring(l, key);
					toLua(l, Reflect.field(val, key));
					Lua.settable(l, -3);
				}
			default:
				if (enableUnsupportedTraces)
					Sys.println('Couldn\'t convert "${Type.typeof(val)}" to Lua.');
				return false;
		}
		return true;
	}

	public static function fromLua(l:State, idx:Int):Dynamic {
		switch (Lua.type(l, idx)) {
			case type if (type == Lua.LUA_TNIL):
				return null;
			case type if (type == Lua.LUA_TBOOLEAN):
				return Lua.toboolean(l, idx);
			case type if (type == Lua.LUA_TNUMBER):
				return Lua.tonumber(l, idx);
			case type if (type == Lua.LUA_TSTRING):
				return Lua.tostring(l, idx);
			case type if (type == Lua.LUA_TTABLE):
				var count:Int = 0;
				var array:Bool = true;
				var maxIndex:Int = 0;

				loopTable(l, idx, {
					if (array) {
						if (Lua.type(l, -2) != Lua.LUA_TNUMBER)
							array = false;
						else {
							var index:Float = Lua.tonumber(l, -2);
							if (index < 1 || index > 100000 || Std.int(index) != index)
								array = false;
							else if (Std.int(index) > maxIndex)
								maxIndex = Std.int(index);
						}
					}
					count++;
				});

				if (array && count > 0 && maxIndex > count * 2 + 16)
					array = false;

				return if (count == 0) {
					{};
				} else if (array) {
					var v:Array<Dynamic> = [];
					loopTable(l, idx, {
						var index:Int = Std.int(Lua.tonumber(l, -2)) - 1;
						if (index >= 0)
							v[index] = fromLua(l, -1);
					});
					cast v;
				} else {
					var v:DynamicAccess<Any> = {};
					loopTable(l, idx, {
						switch Lua.type(l, -2) {
							case t if (t == Lua.LUA_TSTRING):
								var k:String = Lua.tostring(l, -2);
								if (k != null) v.set(k, fromLua(l, -1));
							case t if (t == Lua.LUA_TNUMBER):
								v.set(Std.string(Lua.tonumber(l, -2)), fromLua(l, -1));
						}
					});
					cast v;
				}
			case type if (type == Lua.LUA_TFUNCTION):
				Lua.pushvalue(l, idx);
				return new LuaCallback(cpp.Pointer.fromRaw(l), LuaL.ref(l, Lua.LUA_REGISTRYINDEX));
			default:
				if (enableUnsupportedTraces)
					Sys.println('Couldn\'t convert "${Lua.typename(l, Lua.type(l, idx)).toString()}" to Haxe.');
		}

		return null;
	}

	public static inline function arrayToLua(l:State, arr:Array<Dynamic>):Void {
		Lua.createtable(l, arr.length, 0);

		for (i in 0...arr.length) {
			Lua.pushinteger(l, i + 1);
			toLua(l, arr[i]);
			Lua.settable(l, -3);
		}
	}
}
