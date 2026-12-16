// File:        dpi.js
// Description: Native HiDPI support. Layout values in the pages are authored at
//              96 DPI; initDpi() scales every length in every CSS rule and inline
//              style by dpiScale, and points images at the 125% (_120) versions
//              above 96 DPI.

var dpiScale = 1;
var isHD = false;

function getSystemDpi()
{
    var dpi = 96;
    try
    {
        var shell = new ActiveXObject("WScript.Shell");
        try
        {
            dpi = shell.RegRead("HKCU\\Software\\8GadgetPack\\ForceDPI");
        }
        catch (e)
        {
            dpi = shell.RegRead("HKCU\\Control Panel\\Desktop\\LogPixels");
        }
    }
    catch (e)
    {
        dpi = 96;
    }
    dpi = parseInt(dpi, 10);
    return (isNaN(dpi) || dpi <= 0) ? 96 : dpi;
}

// scale a 96 DPI pixel value to the current DPI
function scalePx(n)
{
    return Math.round(n * dpiScale);
}

function px(n)
{
    return scalePx(n) + "px";
}

// "images/x.png" or "images/x.gif" -> "images/x_120.png" above 96 DPI
function hd(path)
{
    return isHD ? path.replace(/\.(png|gif)$/i, "_120.png") : path;
}

var LENGTH_PROPS = /^(left|top|right|bottom|width|height|margin(-\w+)?|padding(-\w+)?|font-size|line-height|border(-\w+)*)$/;

// scale the lengths in one CSS value; with pxOnly, unitless numbers are left alone
function scaleCssValue(value, pxOnly)
{
    return value.replace(/(^|[\s,\/])(-?\d*\.?\d+)(px)?(?=[\s,\/]|$)/g, function(match, pre, num, unit)
    {
        if (pxOnly && !unit)
        {
            return match;
        }
        return pre + scalePx(parseFloat(num)) + "px";
    });
}

// scale every length and swap every image URL in a style object
function scaleStyle(style)
{
    var decls = style.cssText.split(";");

    for (var i = 0; i < decls.length; i++)
    {
        var colon = decls[i].indexOf(":");
        if (colon < 0)
        {
            continue;
        }

        var prop = decls[i].substring(0, colon).replace(/^\s+|\s+$/g, "").toLowerCase();
        var value = decls[i].substring(colon + 1).replace(/^\s+|\s+$/g, "");
        var newValue = value;

        if (prop == "font")
        {
            newValue = scaleCssValue(newValue, true);
        }
        else if (LENGTH_PROPS.test(prop))
        {
            newValue = scaleCssValue(newValue, false);
        }

        if (isHD)
        {
            newValue = newValue.replace(/url\(\s*(['"]?)([^'")]+?)\.(png|gif)\1\s*\)/gi, "url($1$2_120.png$1)");
        }

        if (newValue != value)
        {
            var camel = prop.replace(/-(\w)/g, function(m, c) { return c.toUpperCase(); });
            style[camel] = newValue;
        }
    }
}

var SIZE_ATTR_TAGS = /^(img|table|td|th|col|colgroup)$/i;

// scale width/height attributes written in the HTML (<img width="264">,
// <col width="44">); percentages and "0*" are left alone
function scaleSizeAttributes(el)
{
    var names = ["width", "height"];
    for (var k = 0; k < names.length; k++)
    {
        var attr = el.attributes ? el.attributes.getNamedItem(names[k]) : null;
        if (attr && attr.specified && /^\d+(px)?$/i.test(attr.value))
        {
            el.setAttribute(names[k], scalePx(parseInt(attr.value, 10)));
        }
    }
}

function initDpi()
{
    var dpi = getSystemDpi();
    dpiScale = dpi / 96;
    isHD = dpi > 96;

    if (dpiScale == 1)
    {
        return;
    }

    var i, j;

    for (i = 0; i < document.styleSheets.length; i++)
    {
        var rules = document.styleSheets[i].rules;
        for (j = 0; j < rules.length; j++)
        {
            scaleStyle(rules[j].style);
        }
    }

    var all = document.all;
    for (i = 0; i < all.length; i++)
    {
        if (all[i].style && all[i].style.cssText)
        {
            scaleStyle(all[i].style);
        }
        if (SIZE_ATTR_TAGS.test(all[i].tagName))
        {
            scaleSizeAttributes(all[i]);
        }
    }

    var images = document.getElementsByTagName("img");
    for (i = 0; i < images.length; i++)
    {
        var src = images[i].getAttribute("src", 2);
        if (src && /^images\/[\w-]+\.(png|gif)$/i.test(src))
        {
            images[i].src = hd(src);
        }
    }
}
